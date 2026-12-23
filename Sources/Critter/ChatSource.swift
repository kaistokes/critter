import Foundation
import CritterCore

/// Where chats come from: Claude's files, or invented ones for `--demo`. Used from one queue only.
protocol ChatSource: AnyObject {
    func snapshot(dismissed: [String: Date], seen: [String: Date], now: Date) -> Snapshot
    func activity(of chat: Chat) -> Activity?
    /// Whether you have switched chat since this or `snapshot` was last called.
    func hasSwitchedChat() -> Bool
}

extension Reader: ChatSource {
    func snapshot(dismissed: [String: Date], seen: [String: Date], now: Date) -> Snapshot {
        read(dismissed: dismissed, seen: seen, now: now)
    }

    func activity(of chat: Chat) -> Activity? {
        chat.cliSessionID.map { activity(cliSessionID: $0) }
    }
}
