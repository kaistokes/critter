import Foundation

/// When each chat was last on screen and each thread was dismissed, kept between launches.
struct Ledger {
    static let keep: TimeInterval = 8 * 24 * 3600
    static let saveEvery: TimeInterval = 60

    private(set) var seen: [String: Date]
    private(set) var dismissed: [String: Date]
    private let defaults: UserDefaults?
    private var unsaved = false
    private var lastSave = Date()

    /// Nil defaults keep everything in memory, for the demo.
    init(defaults: UserDefaults?, now: Date = Date()) {
        self.defaults = defaults
        seen = Self.pruned(defaults?.dictionary(forKey: "seen") as? [String: Date] ?? [:], now: now)
        dismissed = Self.pruned(defaults?.dictionary(forKey: "dismissed") as? [String: Date] ?? [:], now: now)
    }

    func seen(adding id: String?, at now: Date) -> [String: Date] {
        guard let id else { return seen }
        return seen.merging([id: now]) { $1 }
    }

    mutating func markSeen(_ id: String, at now: Date) {
        seen[id] = now
        unsaved = true
    }

    mutating func dismiss(_ threadID: String, at now: Date) {
        dismissed[threadID] = now
        unsaved = true
        save(now: now)
    }

    /// `seen` moves every second while Claude is in front, so it is written at most once a minute.
    mutating func saveIfDue(now: Date) {
        if now.timeIntervalSince(lastSave) >= Self.saveEvery { save(now: now) }
    }

    mutating func save(now: Date = Date()) {
        guard unsaved else { return }
        seen = Self.pruned(seen, now: now)
        dismissed = Self.pruned(dismissed, now: now)
        defaults?.set(seen, forKey: "seen")
        defaults?.set(dismissed, forKey: "dismissed")
        unsaved = false
        lastSave = now
    }

    static func pruned(_ entries: [String: Date], now: Date) -> [String: Date] {
        entries.filter { now.timeIntervalSince($0.value) < keep }
    }
}
