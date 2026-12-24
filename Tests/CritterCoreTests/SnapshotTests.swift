import XCTest
@testable import CritterCore

private let now = Date(timeIntervalSince1970: 1_000_000)
private func ms(_ hoursAgo: Double) -> Double { (now.timeIntervalSince1970 - hoursAgo * 3600) * 1000 }

private func app(_ id: String, _ extra: [String: Any] = [:]) -> AppRecord {
    var d: [String: Any] = ["sessionId": id, "title": id, "originCwd": "/x/Project", "lastActivityAt": ms(1),
                            "lastTurnEdgeAt": ms(1), "lastFocusedAt": ms(0.5)]
    d.merge(extra) { $1 }
    return AppRecord(data: try! JSONSerialization.data(withJSONObject: d))!
}
private func live(_ host: String?, _ status: String, pid: Int = 1) -> LiveRecord {
    var d: [String: Any] = ["pid": pid, "sessionId": "cli-\(pid)", "status": status, "statusUpdatedAt": ms(0.1), "cwd": "/x/Project"]
    if let host { d["hostSessionId"] = host }
    return LiveRecord(data: try! JSONSerialization.data(withJSONObject: d))!
}
private func snapshot(_ apps: [AppRecord], _ lives: [LiveRecord] = [], dismissed: [String: Date] = [:]) -> Snapshot {
    Snapshot(apps: apps, lives: lives, dismissed: dismissed, now: now)
}
private func state(_ a: AppRecord, _ l: LiveRecord? = nil) -> ChatState? { snapshot([a], l.map { [$0] } ?? []).chats.first?.state }

final class SnapshotTests: XCTestCase {
    func testStateRulesInOrder() {
        let ask: [String: Any] = ["at": ms(2)]
        XCTAssertEqual(state(app("a", ["error": "boom"]), live("a", "waiting")), .needsYou)
        XCTAssertEqual(state(app("a", ["standingAsk": ask]), live("a", "busy")), .working)
        XCTAssertEqual(state(app("a", ["error": "boom", "standingAsk": ask])), .failed)
        XCTAssertEqual(state(app("a", ["lastTurnCutShort": true])), .resting)
        XCTAssertEqual(state(app("a", ["lastTurnCutShort": true, "lastFocusedAt": ms(3)])), .failed)
        XCTAssertEqual(state(app("a", ["standingAsk": ask, "lastFocusedAt": ms(3)])), .needsYou)
        XCTAssertEqual(state(app("a", ["lastFocusedAt": ms(3)])), .finished)
        XCTAssertEqual(state(app("a", ["lastFocusedAt": NSNull()])), .finished)
        XCTAssertEqual(state(app("a"), live("a", "idle")), .resting)
        XCTAssertEqual(state(app("a", ["standingAsk": NSNull(), "error": NSNull()])), .resting)
    }

    func testRestingChatsLeaveAfterADay() {
        let old: [String: Any] = ["lastActivityAt": ms(25), "lastTurnEdgeAt": ms(25), "lastFocusedAt": ms(24.5)]
        XCTAssertTrue(snapshot([app("a", old)]).chats.isEmpty)
        XCTAssertEqual(snapshot([app("a", old.merging(["standingAsk": ["at": ms(25)]]) { $1 })]).chats.count, 1)
        XCTAssertTrue(snapshot([app("a", ["isArchived": true])]).chats.isEmpty)
    }

    func testOnlyProjectsWithSomethingGoingOnAreActive() {
        let ask: [String: Any] = ["at": ms(2)]
        let v = snapshot([app("rest", ["originCwd": "/x/Quiet"]), app("rest2", ["originCwd": "/x/Busy"]),
                         app("work", ["originCwd": "/x/Busy"]), app("ask", ["originCwd": "/x/Ask", "standingAsk": ask]),
                         app("fail", ["originCwd": "/x/Fail", "error": "boom"]),
                         app("done", ["originCwd": "/x/Done", "lastFocusedAt": ms(3)])], [live("work", "busy")])
        XCTAssertEqual(v.chats.count, 6)
        XCTAssertEqual(Set(v.chats.filter { $0.state != .resting }.map(\.id)), ["work", "ask", "fail", "done"])
        XCTAssertEqual(Set(v.chats.filter { $0.state != .resting }.map(\.home.name)), ["Busy", "Ask", "Fail", "Done"])
    }

    func testScheduledRunsShareOneThreadShowingTheLatest() {
        let v = snapshot([app("old", ["scheduledTaskId": "brief", "lastActivityAt": ms(5)]),
                         app("new", ["scheduledTaskId": "brief", "lastActivityAt": ms(2)])])
        XCTAssertEqual(v.chats.map(\.id), ["new"])
        XCTAssertEqual(v.chats.first?.home, .scheduled)
    }

    func testHomes() {
        XCTAssertEqual(snapshot([app("a")]).chats.first?.home.name, "Project")
        XCTAssertEqual(snapshot([app("a", ["originCwd": "/L/scratch-workspaces/q/w"])]).chats.first?.home, .noFolder)
    }

    func testTerminalChatsAppearWithoutALink() {
        let c = snapshot([], [live(nil, "busy")]).chats.first
        XCTAssertEqual(c?.state, .working)
        XCTAssertNil(c?.link)
        XCTAssertEqual(snapshot([app("local_1")]).chats.first?.link?.absoluteString, "claude://claude.ai/epitaxy/local_1")
    }

    func testSentHomeUntilSomethingNewHappens() {
        let a = app("a")
        XCTAssertTrue(snapshot([a], dismissed: ["a": now]).chats.isEmpty)
        XCTAssertEqual(snapshot([a], dismissed: ["a": now.addingTimeInterval(-7200)]).chats.count, 1)
    }

    func testNewsOnlyOnChange() {
        let working = snapshot([app("a")], [live("a", "busy")])
        let asking = snapshot([app("a")], [live("a", "waiting")])
        XCTAssertTrue(asking.news(since: nil).isEmpty)
        XCTAssertEqual(asking.news(since: working).map(\.id), ["a"])
        XCTAssertTrue(asking.news(since: asking).isEmpty)
        XCTAssertTrue(working.news(since: asking).isEmpty)
        XCTAssertTrue(asking.news(since: Snapshot(readable: false)).isEmpty)
    }

    func testAChatYouWatchedFinishIsNotUnread() {
        let a = app("a", ["lastFocusedAt": ms(3)])
        XCTAssertEqual(Snapshot(apps: [a], lives: [], dismissed: [:], seen: ["a": now], now: now).chats.first?.state, .resting)
        XCTAssertEqual(snapshot([a, app("b", ["lastFocusedAt": ms(2)])]).onScreenID, "b")
    }

    func testOldUnreadLeavesBeforeOldQuestions() {
        let old: [String: Any] = ["lastActivityAt": ms(60), "lastTurnEdgeAt": ms(60), "lastFocusedAt": ms(61)]
        XCTAssertTrue(snapshot([app("a", old)]).chats.isEmpty)
        XCTAssertEqual(snapshot([app("a", old.merging(["standingAsk": ["at": ms(60)]]) { $1 })]).chats.count, 1)
    }

    func testAttentionOrder() {
        let v = snapshot([app("done", ["lastFocusedAt": ms(9), "lastTurnEdgeAt": ms(8)]),
                         app("ask2", ["standingAsk": ["at": ms(2)]]), app("ask1", ["standingAsk": ["at": ms(3)]])])
        XCTAssertEqual(v.attention.map(\.id), ["ask1", "ask2", "done"])
    }

    /// `top` was woken an hour ago by `nested`, which had just finished a turn, and hasn't been opened since.
    private func family(top: [String: Any] = [:], nested: [String: Any] = [:]) -> [AppRecord] {
        let note: [String: Any] = ["sessionId": "nested", "at": ms(1.1), "batch": ms(1.1)]
        let t: [String: Any] = ["lastFocusedAt": ms(3), "sideSessionWakesSinceUserMessage": 1, "sideSessionNotes": [note]]
        let n: [String: Any] = ["lastFocusedAt": ms(3), "lastTurnEdgeAt": ms(1.1), "lastActivityAt": ms(1.1)]
        return [app("top", t.merging(top) { $1 }), app("nested", n.merging(nested) { $1 })]
    }
    private let ask: [String: Any] = ["standingAsk": ["at": ms(1)]]

    func testNestedNewsShowsOnce() {
        XCTAssertEqual(snapshot(family()).attention.map(\.id), ["nested"])
        XCTAssertEqual(snapshot(family(top: ask, nested: ["standingAsk": ["at": ms(1.1)]])).attention.map(\.id), ["nested"])
        XCTAssertTrue(snapshot(family(nested: ["lastFocusedAt": ms(0.5)])).attention.isEmpty)
        XCTAssertTrue(snapshot(family(), dismissed: ["nested": now]).attention.isEmpty)
    }

    func testAnsweringInTheNestedChatClearsTheOneAbove() {
        XCTAssertTrue(snapshot(family(top: ask), [live("nested", "busy")]).attention.isEmpty)
        let later: [String: Any] = ["lastFocusedAt": ms(0.5), "lastTurnEdgeAt": ms(0.7), "lastActivityAt": ms(0.7)]
        XCTAssertTrue(snapshot(family(top: ask, nested: later)).attention.isEmpty)
    }

    func testAChatAboveStillSpeaksForItself() {
        let read: [String: Any] = ["lastFocusedAt": ms(0.5)]
        XCTAssertEqual(snapshot(family(top: ask, nested: read)).attention.map(\.id), ["top"])
        XCTAssertEqual(snapshot(family(top: ["error": "boom"], nested: read)).attention.map(\.id), ["top"])
        XCTAssertEqual(snapshot(family(nested: read), [live("top", "waiting")]).attention.map(\.id), ["top"])
        XCTAssertEqual(snapshot(family(top: ["sideSessionWakesSinceUserMessage": 0], nested: read)).attention.map(\.id), ["top"])
        XCTAssertEqual(snapshot([family()[0]]).attention.map(\.id), ["top"])
    }

    func testReplyingAboveClearsTheNestedChat() {
        // You opened `top` after the report came, and wrote there.
        let replied: [String: Any] = ["sideSessionWakesSinceUserMessage": NSNull(), "lastFocusedAt": ms(0.9),
                                      "latestUserFrameAt": ms(0.8), "lastTurnEdgeAt": ms(0.95)]
        let nestedAsk: [String: Any] = ["standingAsk": ["at": ms(1.1)]]
        XCTAssertTrue(snapshot(family(top: replied)).attention.isEmpty)
        XCTAssertTrue(snapshot(family(top: replied, nested: nestedAsk)).attention.isEmpty)

        func stillWaits(_ top: [String: Any], _ nested: [String: Any] = nestedAsk, _ lives: [LiveRecord] = [],
                        line: UInt = #line) {
            let all = snapshot(family(top: replied.merging(top) { $1 }, nested: nested), lives).attention.map(\.id)
            XCTAssertTrue(all.contains("nested"), line: line)
        }
        stillWaits(["latestUserFrameAt": ms(2)])
        stillWaits(["lastFocusedAt": ms(3)])
        stillWaits(["sideSessionWakesSinceUserMessage": 1])
        stillWaits([:], ["standingAsk": ["at": ms(0.5)], "lastTurnEdgeAt": ms(0.5), "lastActivityAt": ms(0.5)])
        stillWaits([:], [:], [live("nested", "waiting")])
        stillWaits([:], ["error": "boom"])
    }

    func testAChatAboveWaitsForEveryNestedChatInTheReport() {
        let notes = ["nested", "other"].map { ["sessionId": $0, "at": ms(1.1), "batch": ms(1.1)] as [String: Any] }
        let both = family(top: ["sideSessionNotes": notes], nested: ["lastFocusedAt": ms(0.5)])
        XCTAssertEqual(snapshot(both).attention.map(\.id), ["top"])
        XCTAssertTrue(snapshot(both + [app("other")]).attention.isEmpty)
    }

    func testActivityUsesTheLastTool() {
        let t = """
        {"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read"}]}}
        {"type":"assistant","message":{"content":[{"type":"tool_use","name":"Edit"}]}}
        {"type":"user","message":{"content":[{"type":"tool_result"}]}}
        {"type":"assistant","message":{"content":[{"type":"tool_u
        """
        XCTAssertEqual(Reader.activity(inTranscript: t), .editing)
        XCTAssertEqual(Reader.activity(inTranscript: "junk"), .thinking)
    }

    func testReaderSkipsDeadProcessesAndBadFiles() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let reader = Reader(home: home)
        XCTAssertFalse(reader.read(now: now).readable)

        try FileManager.default.createDirectory(at: reader.sessions, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: reader.records, withIntermediateDirectories: true)
        for pid in [1, 2] {
            try Data(#"{"pid":\#(pid),"sessionId":"s\#(pid)","status":"busy"}"#.utf8)
                .write(to: reader.sessions.appendingPathComponent("\(pid).json"))
        }
        try Data("{oops".utf8).write(to: reader.sessions.appendingPathComponent("3.json"))
        try Data("[]".utf8).write(to: reader.records.appendingPathComponent("local_x.json"))
        let v = reader.read(now: now, isAlive: { $0 == 1 })
        XCTAssertTrue(v.readable)
        XCTAssertEqual(v.chats.map(\.id), ["s1"])
    }

    func testReaderKeepsLastGoodCopyOfAHalfWrittenFile() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let reader = Reader(home: home)
        try FileManager.default.createDirectory(at: reader.records, withIntermediateDirectories: true)
        let file = reader.records.appendingPathComponent("local_a.json")
        try Data(#"{"sessionId":"local_a"}"#.utf8).write(to: file)
        XCTAssertEqual(reader.readApps()?.count, 1)
        try Data("{".utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: now], ofItemAtPath: file.path)
        XCTAssertEqual(reader.readApps()?.count, 1)
    }

    func testAnUnreadTurnThatNeedsYouIsNotJustFinished() {
        let blocked: [String: Any] = ["postTurnSummary": ["status_category": "blocked", "needs_action": "Pick a colour"], "lastFocusedAt": ms(3)]
        let c = snapshot([app("a", blocked)]).chats.first
        XCTAssertEqual(c?.state, .needsYou)
        XCTAssertEqual(c?.detail, "Pick a colour")
        XCTAssertEqual(state(app("a", blocked.merging(["lastFocusedAt": ms(0.5)]) { $1 })), .resting)
        XCTAssertEqual(state(app("a", blocked.merging(["scheduledTaskId": "brief"]) { $1 })), .finished)
        let old = blocked.merging(["lastActivityAt": ms(60), "lastTurnEdgeAt": ms(60), "lastFocusedAt": ms(61)]) { $1 }
        XCTAssertTrue(snapshot([app("a", old)]).chats.isEmpty)
    }

    func testAnArchivedChatStaysAwayWhileItsProcessLives() {
        XCTAssertTrue(snapshot([app("a", ["isArchived": true])], [live("a", "busy")]).chats.isEmpty)
    }

    func testTheNewestOfTwoProcessesSpeaksForAChat() {
        var old = live("a", "waiting", pid: 1)
        old.statusSince = now.addingTimeInterval(-7200)
        let new = live("a", "busy", pid: 2)
        for lives in [[old, new], [new, old]] {
            XCTAssertEqual(snapshot([app("a")], lives).chats.map(\.state), [.working])
            XCTAssertEqual(snapshot([], lives).chats.map(\.state), [.working])
        }
    }

    func testAnOpenQuestionIsNotHiddenByALaterRun() {
        let runs = [app("old", ["scheduledTaskId": "brief", "lastActivityAt": ms(5)]),
                    app("new", ["scheduledTaskId": "brief", "lastActivityAt": ms(0.01)])]
        XCTAssertEqual(snapshot(runs, [live("old", "waiting")]).chats.map(\.id), ["old"])
        XCTAssertEqual(snapshot(runs, [live("old", "idle")]).chats.map(\.id), ["new"])
    }

    func testActivityForOtherToolsAndNewTurns() {
        XCTAssertEqual(Activity(tool: "mcp__tern__run"), .browsing)
        XCTAssertEqual(Activity(tool: "mcp__Claude_Code_iOS_Simulator__control"), .running)
        XCTAssertEqual(Activity(tool: "Artifact"), .editing)
        let edit = #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Edit"}]}}"#
        let note = #"{"type":"user","isMeta":true,"message":{"content":[{"type":"text","text":"x"}]}}"#
        let prompt = #"{"type":"user","message":{"content":"next please"}}"#
        XCTAssertEqual(Reader.activity(inTranscript: edit + "\n" + note), .editing)
        XCTAssertEqual(Reader.activity(inTranscript: edit + "\n" + prompt), .thinking)
    }

    private func makeHome() throws -> Reader {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: home) }
        let reader = Reader(home: home)
        for folder in [reader.sessions, reader.records, reader.projects.appendingPathComponent("p")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return reader
    }

    func testAReusedProcessNumberIsNotTheOldChat() throws {
        let reader = try makeHome()
        try Data(#"{"pid":7,"sessionId":"s","status":"busy","startedAt":\#(ms(5))}"#.utf8)
            .write(to: reader.sessions.appendingPathComponent("7.json"))
        func count(startedHoursAgo h: Double) -> Int {
            reader.read(now: now, isAlive: { _ in true }, startTime: { _ in Date(timeIntervalSince1970: ms(h) / 1000) }).chats.count
        }
        XCTAssertEqual(count(startedHoursAgo: 5.001), 1)
        XCTAssertEqual(count(startedHoursAgo: 1), 0)
        let mine = try XCTUnwrap(Reader.processStart(getpid()))
        XCTAssertLessThan(abs(mine.timeIntervalSinceNow), 3600)
        XCTAssertLessThan(mine, Date())
    }

    func testAHalfWrittenLiveFileKeepsItsLastState() throws {
        let reader = try makeHome()
        let file = reader.sessions.appendingPathComponent("7.json")
        let read = { reader.read(now: now, isAlive: { _ in true }).chats.map(\.state) }
        try Data(#"{"pid":7,"sessionId":"s","status":"busy"}"#.utf8).write(to: file)
        XCTAssertEqual(read(), [.working])
        try Data(#"{"pid":7,"sess"#.utf8).write(to: file)
        XCTAssertEqual(read(), [.working])
        try FileManager.default.removeItem(at: file)
        XCTAssertEqual(read(), [])
    }

    func testUnsentMessagesAreNotChats() throws {
        let reader = try makeHome()
        let queue = reader.records.appendingPathComponent("org/waiting-input")
        try FileManager.default.createDirectory(at: queue, withIntermediateDirectories: true)
        try Data(#"{"sessionId":"local_a","title":"Real"}"#.utf8).write(to: reader.records.appendingPathComponent("org/local_a.json"))
        try Data(#"{"sessionId":"local_a","entries":[]}"#.utf8).write(to: queue.appendingPathComponent("local_a.json"))
        XCTAssertEqual(reader.readApps()?.map(\.title), ["Real"])
    }

    func testABackgroundCommandKeepsAnIdleChatWorking() throws {
        let reader = try makeHome()
        try Data(#"{"pid":7,"sessionId":"s","status":"idle","startedAt":1000000000,"statusUpdatedAt":1000000000}"#.utf8)
            .write(to: reader.sessions.appendingPathComponent("7.json"))
        let log = reader.projects.appendingPathComponent("p/s.jsonl")
        try Data().write(to: log)
        func add(_ text: String) throws {
            let file = try FileHandle(forWritingTo: log)
            try file.seekToEnd()
            try file.write(contentsOf: Data(text.utf8))
            try file.close()
        }
        func start(_ id: String, _ time: String) -> String {
            #"{"type":"user","timestamp":"\#(time)","toolUseResult":{"backgroundTaskId":"\#(id)"}}"# + "\n"
        }
        let read = { reader.read(now: now, isAlive: { _ in true }, startTime: { _ in nil }).chats.first?.state }

        try add(start("before", "1970-01-12T13:46:39.000Z"))
        XCTAssertEqual(read(), .resting, "started before this process, so it died with the last one")
        let line = start("b1", "1970-01-12T13:46:41.000Z")
        try add(String(line.prefix(60)))
        XCTAssertEqual(read(), .resting)
        try add(String(line.dropFirst(60)))
        XCTAssertEqual(read(), .working)
        XCTAssertEqual(reader.activity(cliSessionID: "s"), .running)
        try add(#"{"type":"queue-operation","content":"<task-notification>\n<task-id>b1</task-id>\n<summary>so far</summary>\n</task-notification>"}"# + "\n")
        XCTAssertEqual(read(), .working)
        try add(#"{"type":"queue-operation","content":"<task-notification>\n<task-id>b1</task-id>\n<status>completed</status>\n</task-notification>"}"# + "\n")
        XCTAssertEqual(read(), .resting)
        try add(start("b2", "1970-01-12T13:46:42.000Z"))
        XCTAssertEqual(read(), .working)
        try add(#"{"type":"user","toolUseResult":{"task_id":"b2","message":"stopped"}}"# + "\n")
        XCTAssertEqual(read(), .resting)
    }

    func testBackgroundWorkHidesNeitherAQuestionNorAnUnreadResult() {
        var l = live("a", "idle")
        l.hasBackgroundTask = true
        XCTAssertEqual(state(app("a"), l), .working)
        XCTAssertEqual(state(app("a", ["lastFocusedAt": ms(3)]), l), .finished)
        XCTAssertEqual(state(app("a", ["standingAsk": ["at": ms(1)]]), l), .needsYou)
    }
}
