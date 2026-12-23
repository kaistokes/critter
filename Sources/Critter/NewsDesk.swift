import Foundation
import CritterCore

/// Decides what deserves a notification. Pure: feed it each read in order.
///
/// A change counts once two reads in a row agree on it, which hides states that only last an instant.
struct NewsDesk {
    struct Edition: Equatable {
        var announce: [Chat] = []
        /// Threads that still want attention. A notification for anyone else is out of date.
        var wanted: Set<String> = []
    }

    private var previous: Snapshot?
    private var settled: Snapshot?
    /// True when a change has been seen once and needs another read to confirm it.
    private(set) var isUnsure = false

    mutating func read(_ snapshot: Snapshot, claudeInFront: Bool) -> Edition? {
        guard snapshot.readable else { return nil }
        defer { previous = snapshot }
        guard let settled, let previous else {
            self.settled = snapshot
            return Edition(wanted: Self.wanted(snapshot))
        }

        let now = Self.byThread(snapshot), before = Self.byThread(previous), old = Self.byThread(settled)
        var next = snapshot
        next.chats = []
        isUnsure = false
        for chat in snapshot.chats {
            if let was = before[chat.threadID], was.id == chat.id, was.state == chat.state {
                next.chats.append(chat)
            } else {
                isUnsure = true
                if let kept = old[chat.threadID] { next.chats.append(kept) }
            }
        }
        for gone in settled.chats where now[gone.threadID] == nil && before[gone.threadID] != nil {
            isUnsure = true
            next.chats.append(gone)
        }

        self.settled = next
        let news = next.news(since: settled).filter { !(claudeInFront && $0.id == snapshot.onScreenID) }
        return Edition(announce: news, wanted: Self.wanted(next))
    }

    static func heading(for chat: Chat) -> String {
        switch chat.state {
        case .needsYou: "Needs you"
        case .failed: "Stopped"
        default: "Finished"
        }
    }

    static func body(for chat: Chat) -> String {
        let heading = heading(for: chat)
        guard let detail = chat.detail, !detail.isEmpty else { return heading }
        return "\(heading): \(detail)"
    }

    private static func wanted(_ snapshot: Snapshot) -> Set<String> {
        Set(snapshot.chats.filter(\.state.wantsAttention).map(\.threadID))
    }

    private static func byThread(_ snapshot: Snapshot) -> [String: Chat] {
        Dictionary(snapshot.chats.map { ($0.threadID, $0) }, uniquingKeysWith: { a, _ in a })
    }
}
