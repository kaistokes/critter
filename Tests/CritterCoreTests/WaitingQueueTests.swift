import Foundation
@testable import CritterCore
import Testing

private let now = Date(timeIntervalSince1970: 1_000_000)

/// Chats asking a question, the first having waited longest.
private func snapshot(_ ids: [String], working: Set<String> = [], onScreen: String? = nil, askedLater: [String: TimeInterval] = [:]) -> Snapshot {
    let lives = ids.enumerated().map { index, id in
        let since = (now.timeIntervalSince1970 - 600 + Double(index) + (askedLater[id] ?? 0)) * 1000
        return LiveRecord(data: Data(
            #"{"pid":1,"sessionId":"\#(id)","hostSessionId":"\#(id)","status":"\#(working.contains(id) ? "busy" : "waiting")","statusUpdatedAt":\#(since)}"#.utf8))!
    }
    var v = Snapshot(apps: [], lives: lives, dismissed: [:], now: now)
    v.onScreenID = onScreen
    return v
}

@Suite struct WaitingQueueTests {
    @Test func leavesOutTheChatOnScreen() {
        var queue = WaitingQueue()
        queue.update(snapshot(["a", "b"], onScreen: "a"), claudeInFront: true, now: now)
        #expect(queue.waiting.map(\.id) == ["b"])
        queue.update(snapshot(["a", "b"], onScreen: "b"), claudeInFront: false, now: now)
        #expect(queue.waiting.map(\.id) == ["b", "a"])
    }

    @Test func goesRoundEveryUnansweredChat() {
        var queue = WaitingQueue()
        queue.update(snapshot(["a", "b", "c"], onScreen: "z"), claudeInFront: true, now: now)
        var visited: [String] = []
        for _ in 0..<6 {
            let chat = queue.waiting[0]
            queue.open(chat, now: now)
            visited.append(chat.id)
        }
        #expect(visited == ["a", "b", "c", "a", "b", "c"])
    }

    @Test func aNewQuestionMovesBackToTheFront() {
        var queue = WaitingQueue()
        queue.update(snapshot(["a", "b"], onScreen: "a"), claudeInFront: true, now: now)
        queue.update(snapshot(["a", "b"], onScreen: "z"), claudeInFront: true, now: now)
        #expect(queue.waiting.map(\.id) == ["b", "a"])
        queue.update(snapshot(["a", "b"], onScreen: "z", askedLater: ["a": 0.5]), claudeInFront: true, now: now)
        #expect(queue.waiting.map(\.id) == ["a", "b"])
    }

    @Test func keepsWorkingChatsApart() {
        var queue = WaitingQueue()
        queue.update(snapshot(["a", "b", "c", "d"], working: ["a", "b", "c"], onScreen: "b"), claudeInFront: true, now: now)
        #expect(queue.waiting.map(\.id) == ["d"])
        #expect(queue.working.map(\.id) == ["a", "c"])
        queue.open(queue.working[0], now: now)
        #expect(queue.working.map(\.id) == ["b", "c"])
    }

    @Test func recentChatsAreTheOnesYouJustLeft() {
        var v = snapshot(["here", "asks", "busy", "left", "earlier", "old"], working: ["busy"], onScreen: "here")
        let minutesAgo = ["here": 0.0, "asks": 1, "busy": 3, "left": 2, "earlier": 9, "old": 11]
        for i in v.chats.indices {
            let id = v.chats[i].id
            if ["here", "left", "earlier", "old"].contains(id) { v.chats[i].state = .resting }
            v.chats[i].lastFocused = now.addingTimeInterval(-60 * minutesAgo[id]!)
        }
        var queue = WaitingQueue()
        queue.update(v, claudeInFront: true, now: now)
        #expect(queue.listed.map(\.id) == ["asks"])
        #expect(queue.recent.map(\.id) == ["left", "busy", "earlier"])

        queue.open(queue.recent[0], now: now)
        #expect(queue.recent.map(\.id) == ["here", "busy", "earlier"])
    }

    @Test func aRemovedRecentChatReturnsWhenOpenedAgain() {
        var app = AppRecord(data: Data(#"{"sessionId":"a"}"#.utf8))!
        app.lastActivity = now.addingTimeInterval(-300)
        app.lastTurnEnd = app.lastActivity
        app.lastFocused = now.addingTimeInterval(-120)
        func recent(removed: TimeInterval) -> [String] {
            var queue = WaitingQueue()
            let v = Snapshot(apps: [app], lives: [], dismissed: ["a": now.addingTimeInterval(removed)], now: now)
            queue.update(v, claudeInFront: false, now: now)
            return queue.recent.map(\.id)
        }
        #expect(recent(removed: -60) == [])
        #expect(recent(removed: -180) == ["a"])
    }

    @Test func aMessageIsUnreadUntilYouSeeItHereOrInItsChat() {
        var queue = WaitingQueue()
        queue.update(snapshot(["a", "b", "c"], onScreen: "a"), claudeInFront: true, now: now)
        queue.update(snapshot(["a", "b", "c"], onScreen: "a"), claudeInFront: false, now: now)
        #expect(queue.waiting.map(\.id) == ["b", "c", "a"])
        #expect(queue.unread.map(\.id) == ["b", "c"])

        queue.markRead(queue.unread[0])
        #expect(queue.unread.map(\.id) == ["c"])
        queue.update(snapshot(["a", "b", "c"], onScreen: "a", askedLater: ["b": 0.5]), claudeInFront: false, now: now)
        #expect(Set(queue.unread.map(\.id)) == ["b", "c"])
    }

    @Test func aChatThatNeverOpenedComesBack() {
        var queue = WaitingQueue()
        let all = snapshot(["a"], onScreen: "z")
        queue.update(all, claudeInFront: true, now: now)
        queue.open(queue.waiting[0], now: now)
        #expect(queue.waiting.isEmpty)
        queue.update(all, claudeInFront: true, now: now.addingTimeInterval(6))
        #expect(queue.waiting.map(\.id) == ["a"])
    }
}
