import Foundation

/// These files belong to Claude and aren't documented, so every field is optional and one of the
/// wrong type reads as missing instead of losing the whole record.
struct Fields {
    let raw: [String: Any]

    init?(_ data: Data) {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        raw = o
    }
    init(_ raw: [String: Any]) { self.raw = raw }

    func string(_ key: String) -> String? {
        guard let s = (raw[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
        return s
    }
    func bool(_ key: String) -> Bool { raw[key] as? Bool ?? false }
    func object(_ key: String) -> Fields? { (raw[key] as? [String: Any]).map { Fields($0) } }
    func has(_ key: String) -> Bool { raw[key] != nil && !(raw[key] is NSNull) }
    func date(_ key: String) -> Date? {
        (raw[key] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
    }
}

/// `~/.claude/sessions/<pid>.json`: one per running Claude process.
public struct LiveRecord: Equatable, Sendable {
    public enum Status: String, Sendable { case busy, waiting, idle }

    public var pid: Int32
    public var cliSessionID: String
    public var hostSessionID: String?
    public var status: Status
    public var statusSince: Date?
    /// When the process opened this file.
    public var startedAt: Date?
    /// A shell command is still running in the background. The status says idle meanwhile, so `Reader` finds out
    /// from the transcript.
    public var hasBackgroundTask = false
    public var name: String?
    public var cwd: String?

    public init?(data: Data) {
        guard let f = Fields(data), let pid = (f.raw["pid"] as? NSNumber)?.int32Value,
              let sid = f.string("sessionId") else { return nil }
        self.pid = pid
        cliSessionID = sid
        hostSessionID = f.string("hostSessionId")
        status = f.string("status").flatMap(Status.init(rawValue:)) ?? .idle
        statusSince = f.date("statusUpdatedAt")
        startedAt = f.date("startedAt")
        name = f.string("name")
        cwd = f.string("cwd")
    }
}

/// `claude-code-sessions/**/local_*.json`: the desktop app's own record of a chat.
public struct AppRecord: Equatable, Sendable {
    public var id: String
    public var cliSessionID: String?
    public var title: String?
    public var cwd: String?
    public var isArchived: Bool
    public var lastActivity: Date?
    public var lastFocused: Date?
    public var lastTurnEnd: Date?
    public var asksSince: Date?
    public var isAsking: Bool
    public var error: String?
    public var wasCutShort: Bool
    public var scheduledTaskID: String?
    public var startedBy: String?
    public var summary: String?
    public var needsAction: String?
    /// The last turn ended needing something from you, whether or not a `standingAsk` was saved.
    public var isBlocked: Bool

    public init?(data: Data) {
        guard let f = Fields(data), let id = f.string("sessionId") else { return nil }
        self.id = id
        cliSessionID = f.string("cliSessionId")
        title = f.string("title")
        cwd = f.string("originCwd") ?? f.string("cwd")
        isArchived = f.bool("isArchived")
        lastActivity = f.date("lastActivityAt")
        lastFocused = f.date("lastFocusedAt")
        lastTurnEnd = f.date("lastTurnEdgeAt")
        isAsking = f.has("standingAsk")
        asksSince = f.object("standingAsk")?.date("at")
        error = f.string("error")
        wasCutShort = f.bool("lastTurnCutShort")
        scheduledTaskID = f.string("scheduledTaskId")
        startedBy = f.object("spawnedFrom")?.string("sessionId")
        let post = f.object("postTurnSummary")
        summary = post?.string("status_detail") ?? f.object("turnWrapUp")?.string("description")
        needsAction = post?.string("needs_action")
        isBlocked = post?.string("status_category") == "blocked" && needsAction != nil
    }
}
