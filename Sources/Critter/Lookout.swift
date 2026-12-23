import AppKit
import CritterCore
import SwiftUI

/// Always peeks round the edge of Claude's window, and steps out for a moment when another chat wants you.
/// Point at it for the list of chats waiting, working or on screen lately.
///
/// With a `Stage`, that window stands in for Claude's and its script moves the pointer.
///
/// In other apps it peeks round the edge of the screen while there are messages you haven't seen, then crawls off.
final class Lookout {
    enum Side: String { case left, right }
    /// `leaving` is on its way to peek; `gone` on its way right off.
    private enum Stance { case out, leaving, tucked, gone }

    private static let newsStay: TimeInterval = 6
    private static let helloStay: TimeInterval = 5
    private static let hoverGrace: TimeInterval = 0.25
    /// What still notices the pointer while the critter hides.
    private static let stripWidth = LookoutView.peek + 3
    /// Under the buttons in Claude's title bar.
    private static let usualDrop: CGFloat = 60
    private static let margin: CGFloat = 8

    private let store: ChatStore
    private let defaults: UserDefaults?
    private let stage: Stage?
    private let panel = LookoutPanel()
    /// Made afresh each time the lookout appears, so the critter always starts out hidden.
    private var hosting: LookoutHost?
    private var queue = WaitingQueue()
    private var snapshot = Snapshot()
    /// What the critter hides behind the edge of: Claude's window, or the screen in other apps.
    private var ground: NSRect?
    /// Messages read since you pointed at the critter. They stay listed until you leave, so notes don't move under the pointer.
    private var justRead: Set<String> = []
    private var side: Side
    /// How far down the edge the critter lives.
    private var drop: CGFloat
    /// Where the critter was picked up, and where its top left corner is now, measured from the window's.
    private var drag: (grip: CGPoint, place: CGPoint)?
    private var stance = Stance.tucked
    private var newcomer: Chat?
    private var isHovered = false
    /// Out to show you where it lives, even with nothing to say.
    private var isSayingHello = false
    private var newsEnds: DispatchWorkItem?
    private var helloEnds: DispatchWorkItem?
    private var hoverEnds: DispatchWorkItem?
    private var tuckEnds: DispatchWorkItem?
    private var follower: Timer?

    var claudeInFront = false {
        didSet {
            guard claudeInFront != oldValue else { return }
            // Starts afresh at the other edge.
            hide()
            show(snapshot)
        }
    }

    init(store: ChatStore, defaults: UserDefaults?, stage: Stage? = nil) {
        self.store = store
        self.stage = stage
        if let stage { (panel.level, panel.appearance) = (NSWindow.Level(stage.level.rawValue + 1), stage.appearance) }
        self.defaults = defaults
        side = defaults?.string(forKey: "lookoutSide").flatMap(Side.init) ?? .right
        drop = defaults?.object(forKey: "lookoutDrop") as? CGFloat ?? Self.usualDrop
    }

    func show(_ snapshot: Snapshot) {
        self.snapshot = snapshot
        queue.update(snapshot, claudeInFront: claudeInFront)
        render()
    }

    /// False when there is nowhere to stand, so the news needs another way to reach you.
    func announce(_ chats: [Chat]) -> Bool {
        guard findGround() != nil else { return false }
        guard let chat = chats.first else { return true }
        newcomer = chat
        newsEnds?.cancel()
        newsEnds = after(Self.newsStay + walk - LookoutView.walk) { $0.newcomer = nil }
        render()
        return true
    }

    func sayHello() {
        isSayingHello = true
        render()
        helloEnds?.cancel()
        helloEnds = after(Self.helloStay) { $0.isSayingHello = false }
    }

    func opened(_ chat: Chat) {
        queue.open(chat)
        isHovered = false
        justRead = []
        newcomer = nil
        render()
    }

    func markRead(_ chat: Chat) {
        guard queue.unread.contains(where: { $0.threadID == chat.threadID }) else { return }
        queue.markRead(chat)
        justRead.insert(chat.threadID)
        render()
    }

    var next: Chat? { queue.waiting.first }
    var waiting: Int { queue.waiting.count }

    private func after(_ delay: TimeInterval, _ change: @escaping (Lookout) -> Void) -> DispatchWorkItem {
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            change(self)
            render()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        return work
    }

    // MARK: Drawing

    private func render() {
        let unread = queue.unread
        let chats = claudeInFront ? queue.listed : queue.waiting.filter { chat in
            justRead.contains(chat.threadID) || unread.contains { $0.threadID == chat.threadID }
        }
        let recent = claudeInFront ? queue.recent : []
        let isNeeded = claudeInFront || isSayingHello || !chats.isEmpty
        if !isNeeded, hosting == nil { return hide() }
        follow()
        ground = findGround()
        guard let ground else { return panel.orderOut(nil) }

        // One message is read as soon as it's listed. With more, each is read when you point at it.
        if isHovered, chats.count == 1, unread.count == 1 { return markRead(unread[0]) }

        let news = newcomer.flatMap { new in unread.first { $0.id == new.id } }
        if isNeeded { settle(out: drag != nil || isHovered || isSayingHello || news != nil) } else { leave() }
        let caller = news ?? unread.first ?? chats.first ?? recent.first
        let count = claudeInFront ? queue.waiting.count : unread.count
        let view = LookoutView(
            store: store, caller: caller, count: count, chats: chats, recent: recent, isOpen: isNeeded && isHovered && drag == nil,
            spot: stance == .out ? .out : stance == .gone ? .away : .peeking, side: side,
            opensUp: place(in: ground).y > ground.height / 2,
            onHover: { [weak self] inside in if self?.stage == nil { self?.hover(inside) } },
            onDrag: { [weak self] in self?.dragged() },
            onDrop: { [weak self] in self?.dropped() })
        if let hosting {
            hosting.rootView = view
        } else {
            let made = LookoutHost(rootView: view)
            panel.contentView?.addSubview(made)
            hosting = made
        }
        position()
        panel.orderFrontRegardless()
    }

    private var walk: TimeInterval { LookoutView.walk / store.pace }

    private func settle(out: Bool) {
        if out {
            tuckEnds?.cancel()
            stance = .out
        } else if stance == .out || stance == .gone {
            tuckEnds?.cancel()
            stance = .leaving
            tuckEnds = after(walk) { $0.stance = .tucked }
        }
    }

    private func leave() {
        guard stance != .gone else { return }
        tuckEnds?.cancel()
        stance = .gone
        tuckEnds = after(walk) { $0.hide() }
    }

    private func findGround() -> NSRect? {
        if let stage { return stage.frame }
        return claudeInFront ? ClaudeWindow.frame() : NSScreen.main?.visibleFrame
    }

    private func position() {
        guard let ground, let hosting else { return }
        let view = hosting.rootView, size = hosting.fittingSize
        let place = place(in: ground), perch = LookoutView.perch, border = LookoutView.border
        let left = ground.minX + place.x - (view.side == .right ? size.width - perch.width - border : border)
        let top = ground.maxY - place.y
        let bottom = view.opensUp ? top - perch.height - border : top + border - size.height
        let whole = NSRect(x: left.rounded(), y: bottom.rounded(), width: size.width, height: size.height)

        // Hidden, the panel shrinks to a strip along the edge so it covers next to nothing of the app.
        let strip = NSRect(x: side == .right ? whole.maxX - Self.stripWidth : whole.minX, y: (top - perch.height).rounded(),
                           width: Self.stripWidth, height: perch.height)
        let frame = stance == .tucked ? strip : whole
        // Both move at once, or the critter would jump for a frame.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hosting.frame = whole.offsetBy(dx: -frame.minX, dy: -frame.minY)
        if frame != panel.frame { panel.setFrame(frame, display: true) }
        CATransaction.commit()
    }

    /// The critter's top left corner, measured from the ground's. Its panel reaches exactly to the edge.
    private func place(in ground: NSRect) -> CGPoint {
        if let drag { return drag.place }
        let border = LookoutView.border
        return clamped(CGPoint(x: side == .right ? ground.width - LookoutView.perch.width - border : border, y: drop), in: ground)
    }

    private func clamped(_ p: CGPoint, in ground: NSRect) -> CGPoint {
        CGPoint(x: min(max(p.x, Self.margin), ground.width - LookoutView.perch.width - Self.margin),
                y: min(max(p.y, Self.margin), ground.height - LookoutView.perch.height - Self.margin))
    }

    private func hide() {
        follower?.invalidate()
        follower = nil
        tuckEnds?.cancel()
        stance = .tucked
        isHovered = false
        justRead = []
        drag = nil
        panel.orderOut(nil)
        hosting?.removeFromSuperview()
        hosting = nil
    }

    /// macOS doesn't say when another app's window moves, so look while the lookout is up.
    private func follow() {
        guard follower == nil else { return }
        follower = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self, drag == nil else { return }
            checkPointer()
            if findGround() != ground { render() }
        }
    }

    // MARK: Pointer

    /// Catches what `onHover` misses: macOS can fail to say the pointer came or went while the panel changes size under it.
    private func checkPointer() {
        guard panel.isVisible else { return }
        let inside = panel.frame.contains(stage?.pointer ?? NSEvent.mouseLocation)
        if inside, !isHovered || hoverEnds != nil {
            // Not while you drag something across it, such as a text selection.
            if stage != nil || NSEvent.pressedMouseButtons == 0 { hover(true) }
        } else if !inside, isHovered, hoverEnds == nil {
            hover(false)
        }
    }

    private func hover(_ inside: Bool) {
        hoverEnds?.cancel()
        hoverEnds = nil
        if inside {
            guard !isHovered, drag == nil else { return }
            isHovered = true
            render()
        } else {
            // You've seen the news now, so it needn't stay out for the rest of its time.
            hoverEnds = after(Self.hoverGrace) {
                $0.hoverEnds = nil
                $0.isHovered = false
                $0.justRead = []
                $0.newcomer = nil
            }
        }
    }

    /// Uses the pointer's place on screen, because the window it is dragging moves underneath it.
    private func dragged() {
        guard let ground else { return }
        let mouse = NSEvent.mouseLocation
        let pointer = CGPoint(x: mouse.x - ground.minX, y: ground.maxY - mouse.y)
        if let grip = drag?.grip {
            drag?.place = clamped(CGPoint(x: pointer.x - grip.x, y: pointer.y - grip.y), in: ground)
            position()
        } else {
            let place = place(in: ground)
            drag = (CGPoint(x: pointer.x - place.x, y: pointer.y - place.y), place)
            isHovered = false
            render()
        }
    }

    /// Goes to the nearer side, since it needs an edge to hide behind.
    private func dropped() {
        guard let ground, let place = drag?.place else { return }
        side = place.x + LookoutView.perch.width / 2 < ground.width / 2 ? .left : .right
        drop = place.y
        drag = nil
        newcomer = nil
        defaults?.set(side.rawValue, forKey: "lookoutSide")
        defaults?.set(drop, forKey: "lookoutDrop")
        render()
    }
}

private final class LookoutPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // Above Claude's window even when that floats.
        level = NSWindow.Level(NSWindow.Level.floating.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        title = "Critter lookout"
    }
}

/// Takes the first click, since Critter is never the active app while this shows.
private final class LookoutHost: NSHostingView<LookoutView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
