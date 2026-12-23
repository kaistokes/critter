import Foundation

/// Background shell commands a transcript has started and not yet reported as over.
/// Transcripts only grow and can pass 100 MB, so each update reads just what was added.
struct BackgroundTasks {
    private(set) var running: [String: Date] = [:]
    private var offset: UInt64 = 0

    private static let marks = ["\"backgroundTaskId\":\"", "<task-id>", "\"task_id\":\""].map { Data($0.utf8) }
    private static let chunk = 8 << 20

    mutating func update(from url: URL) {
        guard let file = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? file.close() }
        guard let size = try? file.seekToEnd(), size != offset else { return }
        if size < offset { self = BackgroundTasks() }
        try? file.seek(toOffset: offset)
        var pending = Data()
        while let more = try? file.read(upToCount: Self.chunk), !more.isEmpty {
            pending.append(more)
            // The last line may still be being written; leave it for next time.
            guard let end = pending.lastIndex(of: 0x0A) else { continue }
            let whole = pending[...end]
            autoreleasepool { scan(whole) }
            offset += UInt64(whole.count)
            pending = Data(pending[(end + 1)...])
        }
    }

    private mutating func scan(_ data: Data) {
        var lines = Set<Range<Data.Index>>()
        for mark in Self.marks {
            var from = data.startIndex
            while let hit = data.range(of: mark, in: from..<data.endIndex) {
                let start = data[..<hit.lowerBound].lastIndex(of: 0x0A).map { $0 + 1 } ?? data.startIndex
                let end = data[hit.upperBound...].firstIndex(of: 0x0A) ?? data.endIndex
                lines.insert(start..<end)
                from = end
            }
        }
        for line in lines.sorted(by: { $0.lowerBound < $1.lowerBound }) { read(data[line]) }
    }

    private mutating func read(_ line: Data) {
        guard let f = Fields(line) else { return }
        let result = f.object("toolUseResult")
        if let id = result?.string("backgroundTaskId") {
            running[id] = f.string("timestamp").flatMap { try? Date($0, strategy: .iso8601.year().month().day()
                .time(includingFractionalSeconds: true)) } ?? .distantPast
        }
        if let id = result?.string("task_id") { running[id] = nil }
        // A notice without a status is only progress.
        for notice in String(decoding: line, as: UTF8.self).components(separatedBy: "<task-id>").dropFirst() {
            guard let id = notice.range(of: "</task-id>"), let body = notice.components(separatedBy: "</task-notification>").first,
                  body.contains("<status>") else { continue }
            running[String(notice[..<id.lowerBound])] = nil
        }
    }
}
