import Foundation
@testable import Critter
import CritterCore
import Testing

private let now = Date(timeIntervalSince1970: 1_000_000)

private func snapshot(_ states: [String: String], onScreen: String? = nil, readable: Bool = true) -> Snapshot {
    let lives = states.map { id, status in
        LiveRecord(data: Data(#"{"pid":1,"sessionId":"\#(id)","hostSessionId":"\#(id)","status":"\#(status)"}"#.utf8))!
    }
    var v = Snapshot(apps: [], lives: lives, dismissed: [:], now: now, readable: readable)
    v.chats = v.chats.filter { $0.state != .resting }
    v.onScreenID = onScreen
    return v
}

@Suite struct NewsDeskTests {
    @Test func firstReadIsSilent() {
        var desk = NewsDesk()
        let first = desk.read(snapshot(["a": "waiting"]), claudeInFront: false)
        #expect(first?.announce.isEmpty == true)
        #expect(first?.wanted == ["a"])
        #expect(desk.read(snapshot(["a": "waiting"]), claudeInFront: false)?.announce.isEmpty == true)
    }

    @Test func announcesOnceAfterTwoReadsAgree() {
        var desk = NewsDesk()
        _ = desk.read(snapshot(["a": "busy"]), claudeInFront: false)
        #expect(desk.read(snapshot(["a": "waiting"]), claudeInFront: false)?.announce.isEmpty == true)
        #expect(desk.isUnsure)
        #expect(desk.read(snapshot(["a": "waiting"]), claudeInFront: false)?.announce.map(\.id) == ["a"])
        #expect(desk.read(snapshot(["a": "waiting"]), claudeInFront: false)?.announce.isEmpty == true)
    }

    @Test func aMomentaryStateIsIgnored() {
        var desk = NewsDesk()
        for status in ["busy", "waiting", "busy", "busy"] {
            #expect(desk.read(snapshot(["a": status]), claudeInFront: false)?.announce.isEmpty == true)
        }
    }

    @Test func skipsOnlyTheChatYouAreLookingAt() {
        var desk = NewsDesk()
        _ = desk.read(snapshot(["a": "busy", "b": "busy"], onScreen: "a"), claudeInFront: true)
        _ = desk.read(snapshot(["a": "waiting", "b": "waiting"], onScreen: "a"), claudeInFront: true)
        let news = desk.read(snapshot(["a": "waiting", "b": "waiting"], onScreen: "a"), claudeInFront: true)
        #expect(news?.announce.map(\.id) == ["b"])

        var away = NewsDesk()
        _ = away.read(snapshot(["a": "busy"], onScreen: "a"), claudeInFront: false)
        _ = away.read(snapshot(["a": "waiting"], onScreen: "a"), claudeInFront: false)
        #expect(away.read(snapshot(["a": "waiting"], onScreen: "a"), claudeInFront: false)?.announce.count == 1)
    }

    @Test func answeredChatsAreNoLongerWanted() {
        var desk = NewsDesk()
        _ = desk.read(snapshot(["a": "waiting"]), claudeInFront: false)
        _ = desk.read(snapshot(["a": "busy"]), claudeInFront: false)
        #expect(desk.read(snapshot(["a": "busy"]), claudeInFront: false)?.wanted.isEmpty == true)
    }

    @Test func unreadableFilesNeitherAnnounceNorForget() {
        var desk = NewsDesk()
        _ = desk.read(snapshot(["a": "waiting"]), claudeInFront: false)
        #expect(desk.read(snapshot([:], readable: false), claudeInFront: false) == nil)
        #expect(desk.read(snapshot(["a": "waiting"]), claudeInFront: false)?.announce.isEmpty == true)
    }
}
