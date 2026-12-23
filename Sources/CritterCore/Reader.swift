import Darwin
import Foundation

/// Reads Claude's files. Chat records are re-read only when their modified time changes.
public final class Reader {
    let sessions: URL
    let records: URL
    let projects: URL
    private var focus: FocusLog
    private var cache: [String: (modified: Date, record: AppRecord?)] = [:]
    private var liveCache: [String: LiveRecord] = [:]
    private var transcripts: [String: URL] = [:]
    private var tasks: [String: BackgroundTasks] = [:]
    /// Chats whose turn is over but whose background command is still going.
    private var idleWithTask = Set<String>()

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        sessions = home.appendingPathComponent(".claude/sessions")
        records = home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")
        projects = home.appendingPathComponent(".claude/projects")
        focus = FocusLog(url: home.appendingPathComponent("Library/Logs/Claude/main.log"))
    }

    public func read(dismissed: [String: Date] = [:], seen: [String: Date] = [:], now: Date = Date(),
                     isAlive: (Int32) -> Bool = Reader.processExists,
                     startTime: (Int32) -> Date? = Reader.processStart) -> Snapshot {
        let lives = readLives(isAlive: isAlive, startTime: startTime)
        let apps = readApps()
        _ = focus.update()
        return Snapshot(apps: apps ?? [], lives: lives ?? [], dismissed: dismissed, seen: seen, focus: focus.latest, now: now,
                       readable: apps != nil || lives != nil)
    }

    /// Cheap enough to ask several times a second.
    public func hasSwitchedChat() -> Bool { focus.update() }

    public static func processExists(_ pid: Int32) -> Bool { kill(pid, 0) == 0 || errno == EPERM }

    public static func processStart(_ pid: Int32) -> Date? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let t = info.kp_proc.p_starttime
        return Date(timeIntervalSince1970: Double(t.tv_sec) + Double(t.tv_usec) / 1e6)
    }

    func readLives(isAlive: (Int32) -> Bool, startTime: (Int32) -> Date? = Reader.processStart) -> [LiveRecord]? {
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: sessions.path) else { return nil }
        var fresh: [String: LiveRecord] = [:]
        for file in files where file.hasSuffix(".json") {
            // Caught mid-write, a file doesn't parse. Without the last good copy its chat would seem to stop for a moment.
            let data = try? Data(contentsOf: sessions.appendingPathComponent(file))
            fresh[file] = data.flatMap(LiveRecord.init(data:)) ?? liveCache[file]
        }
        liveCache = fresh
        var lives = fresh.values.filter { live in
            guard isAlive(live.pid) else { return false }
            // A process younger than its file is a stranger that was given a dead chat's number.
            guard let opened = live.startedAt, let started = startTime(live.pid) else { return true }
            return started < opened.addingTimeInterval(60)
        }
        for i in lives.indices where lives[i].status == .idle {
            lives[i].hasBackgroundTask = hasBackgroundTask(lives[i])
        }
        idleWithTask = Set(lives.filter(\.hasBackgroundTask).map(\.cliSessionID))
        return lives
    }

    private func hasBackgroundTask(_ live: LiveRecord) -> Bool {
        guard let url = transcript(live.cliSessionID) else { return false }
        var found = tasks[live.cliSessionID] ?? BackgroundTasks()
        found.update(from: url)
        tasks[live.cliSessionID] = found
        // Background commands die with their process, so ones from before a restart are over.
        return found.running.values.contains { $0 >= live.startedAt ?? .distantPast }
    }

    func readApps() -> [AppRecord]? {
        guard FileManager.default.fileExists(atPath: records.path) else { return nil }
        var seen = Set<String>()
        for path in Self.recordFiles(in: records.path) {
            var info = stat()
            guard stat(path, &info) == 0 else { continue }
            let modified = Date(timeIntervalSince1970: Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1e9)
            seen.insert(path)
            if let hit = cache[path], hit.modified == modified { continue }
            let fresh = autoreleasepool { FileManager.default.contents(atPath: path).flatMap(AppRecord.init(data:)) }
            // A file caught mid-write doesn't parse; keep the last good copy and look again next time.
            if fresh == nil, let old = cache[path]?.record {
                cache[path] = (.distantPast, old)
            } else {
                cache[path] = (modified, fresh)
            }
        }
        cache = cache.filter { seen.contains($0.key) }
        return cache.values.compactMap(\.record)
    }

    /// Lists with `readdir`, which is far quicker than a `FileManager` enumerator for a check made every second.
    static func recordFiles(in folder: String) -> [String] {
        guard let dir = opendir(folder) else { return [] }
        defer { closedir(dir) }
        var found: [String] = []
        while let entry = readdir(dir) {
            let name = withUnsafePointer(to: &entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(NAME_MAX) + 1) { String(cString: $0) }
            }
            if entry.pointee.d_type == DT_DIR {
                // `waiting-input` holds unsent messages in files named like chat records, with the same ID inside.
                if !name.hasPrefix("."), name != "waiting-input" { found += recordFiles(in: folder + "/" + name) }
            } else if name.hasPrefix("local_"), name.hasSuffix(".json") {
                found.append(folder + "/" + name)
            }
        }
        return found
    }

    /// What a working chat is doing, from the last tool in its transcript.
    public func activity(cliSessionID: String) -> Activity {
        if idleWithTask.contains(cliSessionID) { return .running }
        guard let url = transcript(cliSessionID), let file = try? FileHandle(forReadingFrom: url) else { return .thinking }
        defer { try? file.close() }
        guard let size = try? file.seekToEnd() else { return .thinking }
        try? file.seek(toOffset: size - min(size, 128 * 1024))
        guard let data = try? file.readToEnd() else { return .thinking }
        return Self.activity(inTranscript: String(decoding: data, as: UTF8.self))
    }

    static func activity(inTranscript text: String) -> Activity {
        for line in text.split(separator: "\n").reversed() where line.contains("\"tool_use\"") || line.contains("\"type\":\"user\"") {
            guard let f = Fields(Data(line.utf8)) else { continue }
            let content = f.object("message")?.raw["content"] as? [[String: Any]]
            // Tools from before your latest message belong to an earlier turn.
            if f.string("type") == "user", !f.bool("isMeta"), content?.contains(where: { $0["type"] as? String == "tool_result" }) != true {
                return .thinking
            }
            guard f.string("type") == "assistant", let content,
                  let tool = content.last(where: { $0["type"] as? String == "tool_use" })?["name"] as? String
            else { continue }
            return Activity(tool: tool)
        }
        return .thinking
    }

    private func transcript(_ id: String) -> URL? {
        // A chat that changes folder takes its transcript along.
        if let url = transcripts[id], FileManager.default.fileExists(atPath: url.path) { return url }
        let folders = (try? FileManager.default.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)) ?? []
        let url = folders.map { $0.appendingPathComponent(id + ".jsonl") }
            .first { FileManager.default.fileExists(atPath: $0.path) }
        transcripts[id] = url
        return url
    }
}
