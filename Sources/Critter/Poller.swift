import Foundation
import CritterCore

/// Reads chats on its own serial queue and reports to the main thread when something changed.
/// Everything private here is touched only on `queue`.
final class Poller {
    struct Report: Equatable {
        var snapshot: Snapshot
        var activities: [String: Activity]
    }

    private let queue = DispatchQueue(label: "io.github.kaistokes.critter.reader", qos: .utility)
    private let source: ChatSource
    private let onReport: (Report) -> Void
    private let onNews: (NewsDesk.Edition) -> Void
    private var ledger: Ledger
    private var desk = NewsDesk()
    private var last: Report?
    private var lastWanted: Set<String>?
    private var claudeInFront = false
    private var next: DispatchWorkItem?
    private static let glance: TimeInterval = 0.2

    /// Both callbacks arrive on the main thread.
    init(source: ChatSource, ledger: Ledger, onReport: @escaping (Report) -> Void,
         onNews: @escaping (NewsDesk.Edition) -> Void) {
        self.source = source
        self.ledger = ledger
        self.onReport = onReport
        self.onNews = onNews
    }

    func start(claudeInFront: Bool) {
        queue.async {
            self.claudeInFront = claudeInFront
            self.poll()
        }
    }

    func setClaudeInFront(_ value: Bool) {
        queue.async {
            guard value != self.claudeInFront else { return }
            // Up to this moment the chat was on screen, even if the last read was seconds ago.
            if !value, let id = self.last?.snapshot.onScreenID {
                self.ledger.markSeen(id, at: Date())
                self.ledger.save()
            }
            self.claudeInFront = value
            self.poll()
        }
    }

    func dismiss(_ threadID: String) {
        queue.async {
            self.ledger.dismiss(threadID, at: Date())
            self.poll()
        }
    }

    /// Waits, so nothing is lost when the app quits.
    func saveNow() {
        queue.sync { ledger.save() }
    }

    private func poll() {
        next?.cancel()
        let snapshot = look(now: Date())
        report(snapshot)
        if let edition = desk.read(snapshot, claudeInFront: claudeInFront),
           !edition.announce.isEmpty || edition.wanted != lastWanted {
            lastWanted = edition.wanted
            DispatchQueue.main.async { self.onNews(edition) }
        }
        ledger.saveIfDue(now: Date())

        wait(claudeInFront || desk.isUnsure ? 1.0 : 3.0)
    }

    /// Until the next poll, which comes early if you switch chat.
    private func wait(_ delay: TimeInterval) {
        let pause = claudeInFront ? min(delay, Self.glance) : delay
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if delay - pause < 0.01 || source.hasSwitchedChat() { poll() } else { wait(delay - pause) }
        }
        next = work
        queue.asyncAfter(deadline: .now() + pause, execute: work)
    }

    private func look(now: Date) -> Snapshot {
        guard claudeInFront else { return source.snapshot(dismissed: ledger.dismissed, seen: ledger.seen, now: now) }
        // Count the chat on screen as seen before reading, or a turn ending in view flashes up as unread.
        let expected = last?.snapshot.onScreenID
        var snapshot = source.snapshot(dismissed: ledger.dismissed, seen: ledger.seen(adding: expected, at: now), now: now)
        if snapshot.onScreenID != expected {
            snapshot = source.snapshot(dismissed: ledger.dismissed, seen: ledger.seen(adding: snapshot.onScreenID, at: now), now: now)
        }
        if let id = snapshot.onScreenID { ledger.markSeen(id, at: now) }
        return snapshot
    }

    private func report(_ snapshot: Snapshot) {
        var activities = last?.activities ?? [:]
        if claudeInFront {
            activities = [:]
            for chat in snapshot.chats where chat.state == .working { activities[chat.id] = source.activity(of: chat) }
        }
        let report = Report(snapshot: snapshot, activities: activities)
        guard report != last else { return }
        last = report
        DispatchQueue.main.async { self.onReport(report) }
    }
}
