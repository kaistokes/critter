import Foundation

/// The chat you switched to last, from Claude's own log. Its chat records say the same, but about three seconds later.
struct FocusLog {
    struct Entry: Equatable {
        var id: String
        /// To the second, so up to a second before the record's own time for the same switch.
        var at: Date
    }

    private static let marker = "LocalSessions.setFocusedSession: sessionId="
    /// Enough to find the latest switch without reading a whole log at launch.
    private static let firstRead: UInt64 = 1 << 20
    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    let url: URL
    private(set) var latest: Entry?
    private var offset: UInt64?
    /// The start of a line Claude hasn't finished writing.
    private var rest = Data()

    init(url: URL) { self.url = url }

    /// Reads what was added since last time. True when you have switched chat.
    mutating func update() -> Bool {
        var info = stat()
        guard stat(url.path, &info) == 0 else { return false }
        let size = UInt64(info.st_size)
        if offset == size { return false }
        // A shorter file is a new one: Claude starts afresh when the log gets long.
        if let old = offset, size < old { (offset, rest) = (0, Data()) }
        let start = offset ?? (size > Self.firstRead ? size - Self.firstRead : 0)
        guard let file = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? file.close() }
        guard (try? file.seek(toOffset: start)) != nil, let added = try? file.readToEnd() else { return false }
        offset = start + UInt64(added.count)

        rest += added
        guard let end = rest.lastIndex(of: UInt8(ascii: "\n")) else { return false }
        let text = String(decoding: rest[..<end], as: UTF8.self)
        rest = Data(rest[rest.index(after: end)...])
        let before = latest
        for line in text.split(separator: "\n") {
            if let entry = Self.entry(line) { latest = entry }
        }
        return latest?.id != before?.id
    }

    /// Nil for other lines, and for the `null` Claude writes between leaving one chat and showing the next.
    static func entry(_ line: Substring) -> Entry? {
        guard let marker = line.range(of: Self.marker), let at = stamp.date(from: String(line.prefix(19))) else { return nil }
        let id = line[marker.upperBound...].prefix { !$0.isWhitespace && $0 != "," }
        return id.isEmpty || id == "null" ? nil : Entry(id: String(id), at: at)
    }
}
