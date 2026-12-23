import Foundation
@testable import CritterCore
import Testing

private func line(_ second: Int, _ id: String) -> String {
    "2026-12-23 23:27:\(second) [info] [CCD] LocalSessions.setFocusedSession: sessionId=\(id)\n"
}

@Suite struct FocusLogTests {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func append(_ text: String) throws {
        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        try file.seekToEnd()
        try file.write(contentsOf: Data(text.utf8))
    }

    @Test func followsSwitchesAsTheyAreWritten() throws {
        defer { try? FileManager.default.removeItem(at: url) }
        var log = FocusLog(url: url)
        func switched() -> Bool { log.update() }
        #expect(!switched())
        try Data((line(10, "local_a") + "2026-12-23 23:27:11 [info] other sessionId=local_x\n").utf8).write(to: url)
        #expect(switched())
        #expect(log.latest?.id == "local_a")
        #expect(!switched())

        try append(line(20, "null"))
        #expect(!switched())
        #expect(log.latest?.id == "local_a")

        let next = line(21, "local_b")
        try append(String(next.prefix(70)))
        #expect(!switched())
        try append(String(next.dropFirst(70)))
        #expect(switched())
        #expect(log.latest?.id == "local_b")

        try Data(line(30, "local_c").utf8).write(to: url)
        #expect(switched())
        #expect(log.latest?.id == "local_c")
    }

    @Test func theLogLeadsUntilARecordOutdatesIt() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        func app(_ id: String, _ focused: TimeInterval) -> AppRecord {
            var app = AppRecord(data: Data(#"{"sessionId":"\#(id)"}"#.utf8))!
            app.lastFocused = now.addingTimeInterval(focused)
            return app
        }
        func onScreen(loggedAt: TimeInterval) -> String? {
            Snapshot(apps: [app("old", -60), app("left", -30)], lives: [], dismissed: [:], seen: [:],
                    focus: .init(id: "new", at: now.addingTimeInterval(loggedAt)), now: now, readable: true).onScreenID
        }
        #expect(onScreen(loggedAt: -1) == "new")
        #expect(onScreen(loggedAt: -45) == "left")
    }
}
