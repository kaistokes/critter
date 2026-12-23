import AppKit
import CritterCore
import SwiftUI

/// Stands in for Claude's window and your pointer, so the README's recording never shows a real chat.
final class Stage: ObservableObject {
    @Published fileprivate var title = ""
    /// Measured from the top left of the stage.
    @Published fileprivate var cursor = CGPoint(x: 330, y: 215)
    fileprivate let window: NSWindow
    static let size = CGSize(width: 760, height: 330)

    var level: NSWindow.Level { window.level }
    var appearance: NSAppearance? { window.appearance }
    var frame: NSRect { window.frame }
    var pointer: NSPoint { NSPoint(x: frame.minX + cursor.x, y: frame.maxY - cursor.y) }

    init() {
        window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: .borderless, backing: .buffered, defer: false)
        window.level = NSWindow.Level(NSWindow.Level.floating.rawValue + 5)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = NSHostingView(rootView: Scenery(stage: self))
        window.center()
        window.orderFrontRegardless()
    }
}

/// Plays one loop of the scene for `scripts/record-showcase.swift`, then quits.
final class Showcase: NSObject, NSApplicationDelegate {
    private let store = ChatStore()
    private let stage = Stage()
    private let pointer = PointerWindow()
    private lazy var lookout = Lookout(store: store, defaults: nil, stage: stage)
    private var chats: [Chat] = []
    private var onScreen = "search"
    private let start = Date()

    func applicationDidFinishLaunching(_ notification: Notification) {
        chats = [
            chat("search", "Speed up the search index", in: "recipes"),
            chat("photos", "Sort the holiday photos by place", in: "photos"),
            chat("timer", "Fix the oven timer going off early", in: "recipes"),
        ]
        stage.title = "Speed up the search index"
        store.activities = ["photos": .running, "timer": .editing, "search": .editing]
        lookout.claudeInFront = true
        store.open = { [weak self] in self?.open($0) }
        refresh()
        print("\(Int(stage.frame.minX)),\(Int((NSScreen.screens.first?.frame.height ?? 0) - stage.frame.maxY)),\(Int(Stage.size.width)),\(Int(Stage.size.height))")
        fflush(stdout)

        at(2.5) { $0.asks("timer", "Should it also ring when the oven door is open?") }
        at(5.5) { $0.move(to: CGPoint(x: 722, y: 92)) }
        at(7.6) { $0.move(to: CGPoint(x: 560, y: 98)) }
        at(8.4) { $0.store.pointedAt = "timer" }
        at(9.8) {
            $0.store.pointedAt = nil
            $0.store.open($0.chats[2])
        }
        at(10.4) { $0.move(to: CGPoint(x: 330, y: 215)) }
        at(12.5) { _ in NSApp.terminate(nil) }
    }

    private func at(_ time: TimeInterval, _ act: @escaping (Showcase) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + time) { [weak self] in self.map(act) }
    }

    private func move(to place: CGPoint) {
        let from = stage.cursor, began = Date()
        Timer.scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [stage, pointer] timer in
            let part = min(1, Date().timeIntervalSince(began) / 0.8), eased = part * part * (3 - 2 * part)
            stage.cursor = CGPoint(x: from.x + (place.x - from.x) * eased, y: from.y + (place.y - from.y) * eased)
            pointer.follow(stage)
            if part == 1 { timer.invalidate() }
        }
    }

    private func asks(_ id: String, _ question: String) {
        guard let i = chats.firstIndex(where: { $0.id == id }) else { return }
        (chats[i].state, chats[i].since, chats[i].detail) = (.needsYou, Date(), question)
        refresh()
        _ = lookout.announce([chats[i]])
    }

    private func open(_ chat: Chat) {
        onScreen = chat.id
        stage.title = chat.title
        lookout.opened(chat)
        refresh()
    }

    private func refresh() {
        var snapshot = Snapshot(chats: chats)
        snapshot.onScreenID = onScreen
        lookout.show(snapshot)
        pointer.follow(stage)
    }

    private func chat(_ id: String, _ title: String, in folder: String) -> Chat {
        let fields = ["sessionId": id, "title": title, "cwd": "/demo/" + folder]
        var chat = Chat(app: (try? JSONSerialization.data(withJSONObject: fields)).flatMap(AppRecord.init(data:)), live: nil)!
        (chat.state, chat.since) = (.working, start.addingTimeInterval(-240))
        return chat
    }
}

/// The script's pointer needs its own window to pass over the critter's.
private final class PointerWindow: NSPanel {
    init() {
        let arrow = NSCursor.arrow
        super.init(contentRect: NSRect(origin: .zero, size: arrow.image.size), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        contentView = NSImageView(image: arrow.image)
    }

    func follow(_ stage: Stage) {
        level = NSWindow.Level(stage.level.rawValue + 2)
        let tip = NSCursor.arrow.hotSpot
        setFrameTopLeftPoint(NSPoint(x: stage.pointer.x - tip.x, y: stage.pointer.y + tip.y))
        orderFrontRegardless()
    }
}

/// A plain chat window. It isn't Claude's design, only somewhere for the critter to live.
private struct Scenery: View {
    @ObservedObject var stage: Stage
    private let line = Color.black.opacity(0.09)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ForEach(0..<3) { _ in Circle().fill(line).frame(width: 12, height: 12) }
                Text(stage.title).font(.system(size: 13, weight: .semibold)).padding(.leading, 12)
            }
            .padding(16)
            Divider()
            VStack(alignment: .leading, spacing: 14) {
                bars([240]).frame(maxWidth: .infinity, alignment: .trailing)
                bars([420, 460, 300])
                bars([180]).frame(maxWidth: .infinity, alignment: .trailing)
                bars([440, 380])
            }
            .padding(.leading, 90).padding(.trailing, 130).padding(.top, 24)
            .id(stage.title)
            Spacer()
            RoundedRectangle(cornerRadius: 12).strokeBorder(line, lineWidth: 1.5).frame(height: 52)
                .padding(.horizontal, 90).padding(.bottom, 24)
        }
        .frame(width: Stage.size.width, height: Stage.size.height)
        .background(Color(white: 0.985))
    }

    private func bars(_ widths: [CGFloat]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(widths, id: \.self) { RoundedRectangle(cornerRadius: 5).fill(line).frame(width: $0, height: 10) }
        }
    }
}
