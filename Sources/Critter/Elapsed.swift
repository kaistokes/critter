import Foundation

enum Elapsed {
    /// Short enough for a side-panel row: "now", "12 min", "3 hr", "2 days". Nil when the start is unknown.
    static func short(since: Date, now: Date = Date()) -> String? {
        text(since: since, now: now, minute: ("min", "min"), hour: ("hr", "hr"))
    }

    static func spoken(since: Date, now: Date = Date()) -> String? {
        text(since: since, now: now, minute: ("minute", "minutes"), hour: ("hour", "hours"))
    }

    private static func text(since: Date, now: Date, minute: (String, String), hour: (String, String)) -> String? {
        guard since > .distantPast else { return nil }
        let minutes = Int(now.timeIntervalSince(since) / 60)
        func count(_ n: Int, _ unit: (String, String)) -> String { "\(n) \(n == 1 ? unit.0 : unit.1)" }
        if minutes < 1 { return "now" }
        if minutes < 60 { return count(minutes, minute) }
        if minutes < 48 * 60 { return count(minutes / 60, hour) }
        return count(minutes / (24 * 60), ("day", "days"))
    }
}
