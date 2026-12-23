import Foundation
import CritterCore

/// Invented chats that cover every state, some of them moving on every few seconds.
final class Demo: ChatSource {
    private enum Act { case working, asks, finished, failed, resting }
    private struct Part {
        var id: String
        var title: String
        var folder: String?
        var acts: [Act]
        var minutes: Double
        var detail: String?
        var question: String?
        var task: String?
    }

    private static let stepLength: TimeInterval = 6
    private let start = Date()

    private let parts: [Part] = [
        Part(id: "quill", title: "Rewrite the lantern checkout page", folder: "lantern",
             acts: [.working, .working, .asks, .working, .finished, .resting], minutes: 2,
             detail: "New layout is in, with tests", question: "Which of the two layouts should I keep?"),
        Part(id: "moss", title: "Tide tables show the wrong day near midnight", folder: "tidepool",
             acts: [.working, .finished, .working, .working, .asks], minutes: 3,
             detail: "Fixed the time zone and added a test", question: "Should old entries be corrected too?"),
        Part(id: "bram", title: "Pick a name for the orchard newsletter", folder: "orchard",
             acts: [.asks], minutes: 95, detail: "Choose one of three names so I can finish the header and send you the proof"),
        Part(id: "wren", title: "Import last year's harvest spreadsheet", folder: "orchard",
             acts: [.failed], minutes: 41, detail: "The connection dropped while the file was uploading"),
        Part(id: "tansy", title: "Draft a packing list for the coast", folder: nil,
             acts: [.finished], minutes: 12, detail: "List is ready, grouped by bag"),
        Part(id: "fern", title: "Speed up the lantern search index", folder: "lantern", acts: [.working], minutes: 8),
        Part(id: "sorrel", title: "Compare standing desks", folder: nil, acts: [.working], minutes: 1),
        Part(id: "hazel", title: "Port the harbour map to the new tiles", folder: "tidepool", acts: [.working], minutes: 26),
        Part(id: "rook", title: "Morning weather note", folder: nil, acts: [.finished, .finished, .working], minutes: 180,
             detail: "Rain after four, windy tonight", task: "weather"),
        Part(id: "alder", title: "Tidy the orchard photo folder", folder: "orchard", acts: [.resting], minutes: 320),
        Part(id: "briar", title: "Explain the tidepool build settings", folder: "tidepool", acts: [.resting], minutes: 500),
        Part(id: "clover", title: "Weekly backup check", folder: nil, acts: [.resting], minutes: 700, task: "backup"),
    ]

    func snapshot(dismissed: [String: Date], seen: [String: Date], now: Date) -> Snapshot {
        let step = self.step(at: now)
        var apps: [AppRecord] = [], lives: [LiveRecord] = []
        for part in parts {
            let index = step % part.acts.count
            let act = part.acts[index]
            let since = part.acts.count == 1 || step < 1
                ? start.addingTimeInterval(-part.minutes * 60)
                : start.addingTimeInterval(Double(step - held(part, at: step)) * Self.stepLength)
            guard var app = AppRecord(data: json(["sessionId": part.id])) else { continue }
            app.title = part.title
            app.cwd = part.folder.map { "/demo/" + $0 }
            app.scheduledTaskID = part.task
            app.lastActivity = since
            app.lastTurnEnd = since
            app.summary = part.detail
            app.needsAction = part.question ?? part.detail
            switch act {
            case .working:
                if let live = LiveRecord(data: json([
                    "pid": 1, "sessionId": part.id, "hostSessionId": part.id, "status": "busy",
                    "statusUpdatedAt": since.timeIntervalSince1970 * 1000,
                ])) { lives.append(live) }
            case .asks:
                app.isAsking = true
                app.asksSince = since
            case .failed: app.error = part.detail
            case .finished: break
            case .resting: app.lastFocused = since.addingTimeInterval(1)
            }
            apps.append(app)
        }
        return Snapshot(apps: apps, lives: lives, dismissed: dismissed, seen: seen, now: now)
    }

    func activity(of chat: Chat) -> Activity? {
        let offset = parts.firstIndex { $0.id == chat.id } ?? 0
        return Activity.allCases[(step(at: Date()) + offset) % Activity.allCases.count]
    }

    func hasSwitchedChat() -> Bool { false }

    private func step(at now: Date) -> Int { max(0, Int(now.timeIntervalSince(start) / Self.stepLength)) }

    /// How many steps this part has already spent in its current act.
    private func held(_ part: Part, at step: Int) -> Int {
        var steps = 0
        while steps < step, part.acts[(step - steps - 1) % part.acts.count] == part.acts[step % part.acts.count] { steps += 1 }
        return steps
    }

    private func json(_ fields: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: fields)) ?? Data()
    }
}
