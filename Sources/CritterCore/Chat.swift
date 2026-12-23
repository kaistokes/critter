import Foundation

public enum Activity: String, Sendable, CaseIterable {
    case editing, reading, running, browsing, thinking

    public init(tool: String?) {
        switch tool {
        case "Edit", "Write", "NotebookEdit", "Artifact": self = .editing
        case "Read", "Grep", "Glob", "Skill", "ToolSearch": self = .reading
        case "Bash", "Monitor": self = .running
        case "WebSearch", "WebFetch": self = .browsing
        case let t? where t.contains("Browser") || t.contains("chrome") || t.hasPrefix("mcp__tern__"): self = .browsing
        case let t? where t.contains("iOS_Simulator") || t.hasPrefix("mcp__computer-use__"): self = .running
        default: self = .thinking
        }
    }

    public var label: String {
        switch self {
        case .editing: "Writing"
        case .reading: "Reading"
        case .running: "Running commands"
        case .browsing: "Browsing the web"
        case .thinking: "Thinking"
        }
    }
}

public enum ChatState: Equatable, Sendable {
    case needsYou
    case failed
    case finished
    case working
    case resting

    public var label: String {
        switch self {
        case .needsYou: "Needs you"
        case .failed: "Stopped with an error"
        case .finished: "Finished, unread"
        case .working: "Working"
        case .resting: "Resting"
        }
    }

    public var wantsAttention: Bool { self == .needsYou || self == .failed || self == .finished }
}

public enum Home: Hashable, Sendable {
    case project(String)
    case noFolder
    case scheduled

    public var name: String {
        switch self {
        case .project(let path): (path as NSString).lastPathComponent
        case .noFolder: "No folder"
        case .scheduled: "Scheduled"
        }
    }
}

public struct Chat: Identifiable, Equatable, Sendable {
    /// The desktop app's chat ID, or the command-line session ID for a chat run in a terminal.
    public let id: String
    public var isDesktop: Bool
    public var pid: Int32?
    public var cliSessionID: String?
    public var title: String
    public var home: Home
    public var state: ChatState
    public var since: Date
    public var lastActivity: Date
    public var lastFocused: Date?
    public var detail: String?
    public var scheduledTaskID: String?
    /// Needs you according to the turn's summary only, not a saved or open question.
    var isInferredNeed = false

    /// Stays the same between runs of a scheduled task, so one thread plays them all.
    public var threadID: String { scheduledTaskID.map { "task:" + $0 } ?? id }

    public var link: URL? { isDesktop ? URL(string: "claude://claude.ai/epitaxy/\(id)") : nil }
}

extension Chat {
    /// Merges what the desktop app saved with what the running process says now.
    /// `seen` is when Critter last saw this chat on screen. Claude only records when you switch to a chat,
    /// so without it a chat you watched finish would count as unread.
    public init?(app: AppRecord?, live: LiveRecord?, seen: Date? = nil) {
        guard let id = app?.id ?? live?.hostSessionID ?? live?.cliSessionID else { return nil }
        self.id = id
        isDesktop = app != nil || live?.hostSessionID != nil
        pid = live?.pid
        cliSessionID = live?.cliSessionID ?? app?.cliSessionID
        title = app?.title ?? live?.name ?? "Untitled chat"
        scheduledTaskID = app?.scheduledTaskID
        home = Self.home(cwd: app?.cwd ?? live?.cwd, scheduled: scheduledTaskID != nil)
        lastFocused = [app?.lastFocused, seen].compactMap { $0 }.max()
        lastActivity = [app?.lastActivity, live?.statusSince].compactMap { $0 }.max() ?? .distantPast

        let (state, since) = Self.state(app: app, live: live, lastFocused: lastFocused)
        self.state = state
        isInferredNeed = state == .needsYou && live?.status != .waiting && app?.isAsking != true
        self.since = since ?? lastActivity
        switch state {
        case .needsYou: detail = app?.needsAction ?? app?.summary
        case .failed: detail = app?.error ?? "Cut off before it finished"
        case .finished, .resting: detail = app?.summary
        case .working: detail = nil
        }
        // The saved summary describes the last finished turn, not a question asked mid-turn.
        if live?.status == .waiting { detail = "Has a question for you" }
    }

    /// First match wins.
    static func state(app: AppRecord?, live: LiveRecord?, lastFocused: Date?) -> (ChatState, Date?) {
        if live?.status == .waiting { return (.needsYou, live?.statusSince) }
        if live?.status == .busy { return (.working, live?.statusSince) }
        let isBusyBehindTheScenes = live?.hasBackgroundTask == true
        guard let app else { return (isBusyBehindTheScenes ? .working : .resting, live?.statusSince) }
        if app.error != nil { return (.failed, app.lastTurnEnd) }
        if app.isAsking { return (.needsYou, app.asksSince ?? app.lastTurnEnd) }
        let isUnread = app.lastTurnEnd.map { (lastFocused ?? .distantPast) < $0 } ?? false
        // The sidebar shows a blocked scheduled run as unread, not as waiting for you.
        if isUnread, app.isBlocked, app.scheduledTaskID == nil { return (.needsYou, app.lastTurnEnd) }
        // Pressing Stop also counts as cut short, so it's only news if you haven't looked since.
        if isUnread { return (app.wasCutShort ? .failed : .finished, app.lastTurnEnd) }
        if isBusyBehindTheScenes { return (.working, live?.statusSince) }
        return (.resting, app.lastTurnEnd)
    }

    static func home(cwd: String?, scheduled: Bool) -> Home {
        if scheduled { return .scheduled }
        guard let cwd, !cwd.contains("/scratch-workspaces/") else { return .noFolder }
        return .project(cwd)
    }
}
