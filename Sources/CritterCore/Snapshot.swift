import Foundation

/// Every chat worth showing at one moment.
public struct Snapshot: Equatable, Sendable {
    public var chats: [Chat]
    /// False when neither of Claude's folders could be read, so no access isn't mistaken for no chats.
    public var readable: Bool
    /// The desktop chat you switched to most recently, which is the one on screen when Claude is in front.
    public var onScreenID: String?

    public static let restingStay: TimeInterval = 24 * 3600
    public static let unreadStay: TimeInterval = 48 * 3600
    public static let questionStay: TimeInterval = 7 * 24 * 3600

    public init(chats: [Chat] = [], readable: Bool = true) {
        self.chats = chats
        self.readable = readable
    }

    /// `dismissed` maps a thread to when it was dismissed; it returns once its chat does something newer, or once you open it if it was resting.
    public init(apps: [AppRecord], lives: [LiveRecord], dismissed: [String: Date], seen: [String: Date] = [:],
                now: Date, readable: Bool = true) {
        self.init(apps: apps, lives: lives, dismissed: dismissed, seen: seen, focus: nil, now: now, readable: readable)
    }

    init(apps: [AppRecord], lives: [LiveRecord], dismissed: [String: Date], seen: [String: Date],
         focus: FocusLog.Entry?, now: Date, readable: Bool) {
        var liveByHost: [String: LiveRecord] = [:]
        var terminal: [LiveRecord] = []
        for l in lives {
            guard let host = l.hostSessionID else { terminal.append(l); continue }
            // A restarted chat can briefly have two processes; the one that spoke last is the real one.
            if let other = liveByHost[host], (other.statusSince ?? .distantPast) >= (l.statusSince ?? .distantPast) { continue }
            liveByHost[host] = l
        }
        let known = Set(apps.map(\.id))
        var all = apps.filter { !$0.isArchived }.compactMap { Chat(app: $0, live: liveByHost[$0.id], seen: seen[$0.id]) }
        Self.quietRepeats(&all, apps: apps, lives: liveByHost, dismissed: dismissed)
        all += liveByHost.values.filter { !known.contains($0.hostSessionID!) }.compactMap { Chat(app: nil, live: $0) }
        all += terminal.compactMap { Chat(app: nil, live: $0) }

        var latest: [String: Chat] = [:]
        for c in all {
            if let other = latest[c.threadID], Self.precedence(other) >= Self.precedence(c) { continue }
            latest[c.threadID] = c
        }
        chats = latest.values
            .filter { Self.isVisible($0, now: now) }
            .filter { c in dismissed[c.threadID].map { Self.isBack(c, since: $0) } ?? true }
            .sorted { ($0.since, $0.id) < ($1.since, $1.id) }
        self.readable = readable
        let recorded = apps.filter { $0.lastFocused != nil }.max { $0.lastFocused! < $1.lastFocused! }
        // A record from well after the log's last switch means Claude no longer logs them.
        if let focus, focus.at.addingTimeInterval(2) >= recorded?.lastFocused ?? .distantPast {
            onScreenID = focus.id
        } else {
            onScreenID = recorded?.id
        }
    }

    /// The same news can wait in a nested chat and in the one that started it. A chat that only passes on what its nested
    /// chats said rests while they speak for themselves, and once you've dealt with them there. A nested chat rests once
    /// you've replied in the chat that passed its news on.
    private static func quietRepeats(_ chats: inout [Chat], apps: [AppRecord], lives: [String: LiveRecord],
                                     dismissed: [String: Date]) {
        let records = Dictionary(apps.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var answered: [String: Date] = [:]
        let before = Dictionary(chats.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for app in apps {
            // Messages Claude sends itself count as yours, but you can't have replied to news without going there.
            let visited = before[app.id]?.lastFocused ?? app.lastFocused ?? .distantPast
            for (id, at) in app.answered where visited >= at { answered[id] = max(answered[id] ?? at, at) }
        }
        for i in chats.indices where chats[i].state == .needsYou || chats[i].state == .finished {
            let id = chats[i].id
            // A question open right now is the chat's own, and it's stuck until you answer.
            guard let app = records[id], lives[id]?.status != .waiting else { continue }
            // The report is written just after the turn it's about.
            if let at = answered[id], let end = app.lastTurnEnd, end <= at.addingTimeInterval(1) {
                (chats[i].state, chats[i].detail) = (.resting, app.summary)
                continue
            }
            guard let relay = app.relay else { continue }
            let isRepeat = relay.from.allSatisfy { source in
                guard let nested = records[source] else { return false }
                if lives[source]?.status == .busy { return true }
                if let end = nested.lastTurnEnd, let told = app.lastTurnEnd, end > told { return true }
                let dismissal = dismissed[source] ?? .distantPast
                if let chat = before[source], chat.state.wantsAttention, chat.lastActivity > dismissal { return true }
                // Having read the nested chat doesn't answer a question this one asked for itself.
                let visited = max(before[source]?.lastFocused ?? nested.lastFocused ?? .distantPast, dismissal)
                return !app.isAsking && visited >= relay.at
            }
            if isRepeat { (chats[i].state, chats[i].detail) = (.resting, app.summary) }
        }
    }

    /// The latest run of a scheduled task stands for them all, unless an earlier one is still open and needs you.
    private static func precedence(_ c: Chat) -> (Int, Date) {
        (c.state == .needsYou && c.pid != nil ? 1 : 0, c.lastActivity)
    }

    /// A resting chat also returns when you open it again. One that wants you doesn't, or it couldn't be dismissed from view.
    private static func isBack(_ c: Chat, since dismissed: Date) -> Bool {
        c.lastActivity > dismissed || c.state == .resting && (c.lastFocused ?? .distantPast) > dismissed
    }

    static func isVisible(_ c: Chat, now: Date) -> Bool {
        let quiet = now.timeIntervalSince(c.lastActivity)
        switch c.state {
        case .working: return true
        case .needsYou: return c.pid != nil || quiet < (c.isInferredNeed ? unreadStay : questionStay)
        case .failed, .finished: return quiet < unreadStay
        case .resting: return quiet < restingStay
        }
    }

    /// Longest wait first, questions before failures before finished work.
    public var attention: [Chat] {
        [ChatState.needsYou, .failed, .finished].flatMap { s in chats.filter { $0.state == s } }
    }

    /// Chats that newly want you since `old`. Nil means first look, which never notifies.
    public func news(since old: Snapshot?) -> [Chat] {
        guard let old, old.readable else { return [] }
        let before = Dictionary(old.chats.map { ($0.threadID, $0) }, uniquingKeysWith: { a, _ in a })
        return chats.filter { c in
            guard c.state.wantsAttention else { return false }
            guard let was = before[c.threadID] else { return true }
            return was.state != c.state || was.id != c.id
        }
    }
}
