import Foundation

/// Who to see next: every chat that wants you except the one you're looking at.
///
/// Chats you haven't been to come first, in `Snapshot.attention` order. One you visited but left unanswered goes to the
/// back, so asking for the next chat again and again goes round them all.
public struct WaitingQueue {
    private struct Visit { var since: Date, turn: Int }

    /// How long Claude gets to record that it switched to a chat.
    static let switchTime: TimeInterval = 5
    static let recentStay: TimeInterval = 10 * 60

    public private(set) var waiting: [Chat] = []
    /// Busy chats other than the one you're looking at, longest at it first.
    public private(set) var working: [Chat] = []
    /// Desktop chats you were in lately and that `listed` leaves out, latest first.
    public private(set) var recent: [Chat] = []
    /// What to show first: whoever is waiting, or whoever is working when nobody is.
    public var listed: [Chat] { waiting.isEmpty ? working : waiting }
    /// Waiting chats whose message you haven't seen, either here or in the chat itself.
    public var unread: [Chat] { waiting.filter { read[$0.threadID] != $0.since } }
    /// When each message you've seen began, so a chat's next one counts as new.
    private var read: [String: Date] = [:]
    private var visits: [String: Visit] = [:]
    private var turn = 0
    private var opening: (id: String, until: Date)?
    private var snapshot = Snapshot()
    private var claudeInFront = false

    public init() {}

    public mutating func update(_ snapshot: Snapshot, claudeInFront: Bool, now: Date = Date()) {
        self.snapshot = snapshot
        self.claudeInFront = claudeInFront
        arrange(now: now)
    }

    /// Counts the chat as on screen straight away, because Claude's own record of it comes a moment later.
    public mutating func open(_ chat: Chat, now: Date = Date()) {
        opening = (chat.id, now.addingTimeInterval(Self.switchTime))
        arrange(now: now)
    }

    public mutating func markRead(_ chat: Chat) { read[chat.threadID] = chat.since }

    private mutating func arrange(now: Date) {
        if let opening, snapshot.onScreenID == opening.id || now >= opening.until { self.opening = nil }
        let onScreen = opening?.id ?? (claudeInFront ? snapshot.onScreenID : nil)
        let wanting = snapshot.attention

        // A chat that asks something new since your visit counts as unvisited.
        visits = visits.filter { id, visit in wanting.contains { $0.threadID == id && $0.since == visit.since } }
        read = read.filter { id, since in wanting.contains { $0.threadID == id && $0.since == since } }
        if let chat = wanting.first(where: { $0.id == onScreen }) {
            markRead(chat)
            turn += 1
            visits[chat.threadID] = Visit(since: chat.since, turn: turn)
        }
        waiting = wanting.enumerated().filter { $0.element.id != onScreen }
            .sorted { (lastTurn($0.element), $0.offset) < (lastTurn($1.element), $1.offset) }
            .map(\.element)
        working = snapshot.chats.filter { $0.state == .working && $0.id != onScreen }
        let shown = Set(listed.map(\.id)), oldest = now.addingTimeInterval(-Self.recentStay)
        recent = snapshot.chats
            .filter { $0.isDesktop && $0.id != onScreen && !shown.contains($0.id) && lastSeen($0) > oldest }
            .sorted { lastSeen($0) > lastSeen($1) }
    }

    private func lastSeen(_ chat: Chat) -> Date { chat.lastFocused ?? .distantPast }

    private func lastTurn(_ chat: Chat) -> Int { visits[chat.threadID]?.turn ?? 0 }
}
