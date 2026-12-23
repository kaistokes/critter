import Foundation

/// Where the studio and Claude meet. Claude works in this folder: it draws in `drafts` and answers through `critter`.
struct StudioFolder {
    struct Entry: Identifiable {
        /// Its path inside the folder, which is also how Claude is told about it.
        let id: String
        let file: Result<DesignFile, DesignFile.Problem>
        let changed: Date

        var design: Design? { try? file.get().design }
        var isMine: Bool { id.hasPrefix("mine/") }
        var stem: String { String(id.split(separator: "/").last!.dropLast(".json".count)) }
    }

    struct Message: Codable, Equatable {
        enum Sender: String, Codable { case you, claude }
        let from: Sender
        let text: String
        /// The version it's about.
        var about: String?
        var at = Date()
    }

    enum Claude { case listening, working, away }

    static let standard = StudioFolder(root: ProcessInfo.processInfo.environment["CRITTER_STUDIO"].map { URL(fileURLWithPath: $0) }
        ?? URL.applicationSupportDirectory.appendingPathComponent("Critter/Studio"))

    let root: URL
    private var drafts: URL { root.appendingPathComponent("drafts") }
    private var mine: URL { root.appendingPathComponent("mine") }
    private var examples: URL { root.appendingPathComponent("examples") }
    private var messagesFile: URL { root.appendingPathComponent("chat/messages.jsonl") }
    /// How many messages Claude has been given.
    private var heardFile: URL { root.appendingPathComponent("chat/heard") }
    /// The process that is waiting for the next one.
    private var listenerFile: URL { root.appendingPathComponent("chat/listener") }

    /// Written afresh each time, because an update can move the app or improve the guide.
    func prepare() throws {
        let files = FileManager.default
        for folder in [drafts, mine, examples, messagesFile.deletingLastPathComponent()] {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try Data(StudioGuide.text.utf8).write(to: root.appendingPathComponent("GUIDE.md"), options: .atomic)
        let app = (Bundle.main.executablePath ?? CommandLine.arguments[0]).replacingOccurrences(of: "'", with: "'\\''")
        let tool = root.appendingPathComponent("critter")
        try Data("#!/bin/bash\nexport CRITTER_STUDIO=\"$(cd \"$(dirname \"$0\")\" && pwd)\"\nexec '\(app)' --studio \"$@\"\n".utf8).write(to: tool, options: .atomic)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
        for design in [Design.frog, .duck, .hedgehog] {
            let data = try JSONSerialization.data(withJSONObject: design.fields, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: examples.appendingPathComponent(design.id + ".json"), options: .atomic)
        }
    }

    // MARK: Critters

    /// Yours first, then drafts in the order of their names.
    func entries() -> [Entry] { entries(in: "mine") + entries(in: "drafts") }

    func ownDesigns() -> [Design] { entries(in: "mine").compactMap(\.design) }

    private func entries(in folder: String) -> [Entry] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent(folder).path)) ?? []
        return names.filter { $0.hasSuffix(".json") && !$0.hasPrefix(".") }.sorted().map { name in
            let url = root.appendingPathComponent(folder).appendingPathComponent(name)
            let id = (folder == "mine" ? "own-" : "draft-") + name.dropLast(".json".count)
            let changed = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            return Entry(id: "\(folder)/\(name)", file: Self.read(url, id: id), changed: changed ?? .distantPast)
        }
    }

    static func read(_ url: URL, id: String) -> Result<DesignFile, DesignFile.Problem> {
        do { return .success(try DesignFile(Data(contentsOf: url), id: id)) } catch let problem as DesignFile.Problem {
            return .failure(problem)
        } catch { return .failure(DesignFile.Problem(error.localizedDescription)) }
    }

    /// Puts a draft among your critters. `otter-a` and `otter-b` are versions of one otter, so the second replaces the first.
    func keep(_ entry: Entry) throws -> Design {
        let data = try Data(contentsOf: root.appendingPathComponent(entry.id))
        let stem = Self.family(entry.stem), place = mine.appendingPathComponent(stem + ".json")
        let design = try DesignFile(data, id: "own-" + stem).design
        try data.write(to: place, options: .atomic)
        return design
    }

    static func family(_ stem: String) -> String {
        let parts = stem.split(separator: "-")
        return parts.count > 1 && parts.last!.count == 1 ? parts.dropLast().joined(separator: "-") : stem
    }

    func remove(_ entry: Entry) throws {
        try FileManager.default.trashItem(at: root.appendingPathComponent(entry.id), resultingItemURL: nil)
    }

    // MARK: The chat

    func messages() -> [Message] {
        guard let text = try? String(contentsOf: messagesFile, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { try? JSONDecoder().decode(Message.self, from: Data($0.utf8)) }
    }

    func add(_ message: Message) throws {
        // Critter and Claude's tool both write here, so each message goes on the end in one write.
        let file = open(messagesFile.path, O_WRONLY | O_APPEND | O_CREAT, 0o600)
        guard file >= 0 else { throw CocoaError(.fileWriteUnknown) }
        let handle = FileHandle(fileDescriptor: file, closeOnDealloc: true)
        try handle.write(contentsOf: try JSONEncoder().encode(message) + Data("\n".utf8))
    }

    private var heard: Int { (try? String(contentsOf: heardFile, encoding: .utf8)).flatMap(Int.init) ?? 0 }

    /// What you've said that Claude hasn't been given.
    func unheard() -> [Message] { messages().dropFirst(heard).filter { $0.from == .you } }

    func markHeard(upTo count: Int) throws { try Data("\(count)".utf8).write(to: heardFile, options: .atomic) }

    func startListening() throws { try Data("\(getpid())".utf8).write(to: listenerFile, options: .atomic) }

    private var listener: pid_t? { (try? String(contentsOf: listenerFile, encoding: .utf8)).flatMap(pid_t.init) }

    /// Only the newest one listens, or a forgotten chat would take your messages.
    var isListenerMe: Bool { listener == getpid() }

    func claude(now: Date = Date()) -> Claude {
        if let listener, kill(listener, 0) == 0 { return .listening }
        let given = (try? heardFile.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        let replied = messages().last { $0.from == .claude }?.at ?? .distantPast
        // It draws for a few minutes, then replies and starts listening again.
        return given > replied && now.timeIntervalSince(given) < 900 || now.timeIntervalSince(replied) < 60 ? .working : .away
    }
}
