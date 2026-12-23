import CritterCore
import SwiftUI

/// The critter with a count of who is waiting, and any notes beside it. The chats are all waiting or all working,
/// with the ones you were in lately below.
struct LookoutView: View {
    enum Spot { case out, peeking, away }

    static let perch = CGSize(width: 48, height: 50)
    static let noteWidth: CGFloat = 280
    static let gap: CGFloat = 8
    static let mostNotes = 5
    static let mostRecent = 4
    /// How much of the hidden critter shows, about as far as one eye.
    static let peek: CGFloat = 18
    /// How long the critter takes to step out or hide.
    static let walk: TimeInterval = 0.6
    /// Room around everything for the shadows.
    static let border: CGFloat = 14

    let store: ChatStore
    /// Who a click on the critter opens.
    let caller: Chat?
    let count: Int
    let chats: [Chat]
    let recent: [Chat]
    let isOpen: Bool
    let spot: Spot
    let side: Lookout.Side
    let opensUp: Bool
    let onHover: (Bool) -> Void
    let onDrag: () -> Void
    let onDrop: () -> Void

    var body: some View {
        HStack(alignment: opensUp ? .bottom : .top, spacing: Self.gap) {
            if side == .right, isOpen, !isIdle { list }
            perch
            if side == .left, isOpen, !isIdle { list }
        }
        .fixedSize()
        .padding(Self.border)
        // macOS sends the pointer straight through fully clear pixels. This also joins the critter to its notes,
        // so crossing the gap doesn't count as leaving.
        .background(Color.black.opacity(0.005))
        .onHover(perform: onHover)
    }

    private var isIdle: Bool { chats.isEmpty && recent.isEmpty }

    private var list: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(chats.prefix(Self.mostNotes), id: \.threadID) { chat in
                // Unlike `onHover`, this also notices a pointer that was already there when the note appeared.
                Note(store: store, chat: chat).onContinuousHover { if case .active = $0 { store.markRead(chat) } }
            }
            if chats.count > Self.mostNotes { Tab(text: "and \(chats.count - Self.mostNotes) more") }
            if !chats.isEmpty, !recent.isEmpty {
                Capsule().fill(Color.primary.opacity(0.3)).frame(height: 2).padding(.horizontal, 4).padding(.vertical, 5)
            }
            ForEach(recent.prefix(Self.mostRecent), id: \.threadID) { Note(store: store, chat: $0, isRecent: true) }
        }
        .frame(width: Self.noteWidth, alignment: .leading)
        .modifier(FadeIn(from: side))
    }

    private var perch: some View {
        Caller(design: store.critter, count: count, colour: caller.map { Palette.color($0.state) } ?? .clear, spot: spot, side: side, isDozing: isOpen && isIdle)
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .onChanged { _ in onDrag() }
                .onEnded { _ in onDrop() })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityHint(caller == nil ? "" : "Opens the chat")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, open)
    }

    private func open() {
        if let caller { store.open(caller) }
    }

    private var spoken: String {
        guard let caller else { return "Nothing is waiting for you" }
        return "\(chats.isEmpty ? "Recent chats" : "\(chats.count) \(caller.state.wantsAttention ? "waiting" : "working")"). \(caller.title)"
    }
}

/// Walks in from past the edge, peeks round it, and steps right out. Out with nothing to show, it dozes off.
struct Caller: View {
    static let step: TimeInterval = 0.1
    /// Moves the critter out past the edge, except for the part that peeks.
    private static let hidden = LookoutView.border + (LookoutView.perch.width + CritterView.size.width) / 2 - LookoutView.peek
    /// Leaning, only the corner of its head shows. This is how far that is from its middle.
    private static let lean = (tilt: Angle.degrees(40), reach: CGFloat(20), lift: CGFloat(-6))
    private static let leaning = LookoutView.border + LookoutView.perch.width / 2 + lean.reach - LookoutView.peek
    /// Every design stands on the bottom row, so it turns about a point below its middle.
    private static let middle = UnitPoint(x: 0.5, y: 0.59)
    private static let badge: CGFloat = 16

    let design: Design
    let count: Int
    let colour: Color
    let spot: LookoutView.Spot
    let side: Lookout.Side
    let isDozing: Bool
    @State private var idleSince = Date.distantFuture
    /// Always starts out of sight, so it crawls in.
    @State private var here = LookoutView.Spot.away
    @State private var isWalking = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: Self.step, paused: !isWalking && (!isDozing || still))) { tick in
            if isDozing, !isWalking {
                // Without motion, a still picture of it asleep.
                DozingCritter(design: design, age: still ? 2.4 : tick.date.timeIntervalSince(idleSince), isMirrored: side == .left)
            } else {
                CritterView(design: design, pose: isWalking ? .stepping(Self.half(at: tick.date)) : count > 0 ? .waiting : .standing)
            }
        }
        // It always looks away from the edge it hides behind.
        .rotationEffect(isLeaning ? -Self.lean.tilt : .zero, anchor: Self.middle)
        .scaleEffect(x: side == .right ? 1 : -1)
        // Tilted, its feet would hang below the strip that stays on screen.
        .offset(y: isLeaning ? Self.lean.lift : 0)
        .frame(width: LookoutView.perch.width, height: LookoutView.perch.height, alignment: .bottom)
        .offset(x: shift(peeking: hidden, away: hidden + LookoutView.peek + 2))
        // Stays in view while the critter hides, to tell a peek that needs you from one that doesn't.
        .overlay(alignment: side == .right ? .topTrailing : .topLeading) {
            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .frame(minWidth: Self.badge, minHeight: Self.badge)
                    .background(Capsule().fill(colour))
                    .offset(x: shift(peeking: LookoutView.border - 1, away: LookoutView.border + 2 * Self.badge))
            }
        }
        .onAppear(perform: walk)
        .onChange(of: spot, walk)
        .onChange(of: isDozing && !isWalking, initial: true) { _, idle in idleSince = idle ? .now : .distantFuture }
    }

    /// Which half of a step it's on.
    static func half(at time: Date) -> Int { Int(time.timeIntervalSinceReferenceDate / step) % 2 }

    private var isLeaning: Bool { design.leans && here != .out }
    private var hidden: CGFloat { design.leans ? Self.leaning : Self.hidden }

    private func walk() {
        guard here != spot else { return }
        guard !still else { return here = spot }
        isWalking = true
        let motion: Animation = spot == .out ? .spring(duration: LookoutView.walk, bounce: 0.2) : .easeInOut(duration: LookoutView.walk)
        withAnimation(motion) { here = spot } completion: { isWalking = false }
    }

    /// Towards the edge.
    private func shift(peeking: CGFloat, away: CGFloat) -> CGFloat {
        let distance = switch here {
        case .out: CGFloat(0)
        case .peeking: peeking
        case .away: away
        }
        return side == .right ? distance : -distance
    }
}

/// Notes slide out from the critter's side as they appear.
private struct FadeIn: ViewModifier {
    let from: Lookout.Side
    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var still

    init(from side: Lookout.Side) { from = side }

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .offset(x: isShown || still ? 0 : from == .right ? 12 : -12)
            .onAppear { withAnimation(.easeOut(duration: 0.22)) { isShown = true } }
    }
}

private struct Card: View {
    var lit = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        shape.fill(Color(nsColor: .windowBackgroundColor))
            .overlay(shape.fill(Color.primary.opacity(lit ? 0.06 : 0)))
            .overlay(shape.strokeBorder(Color.primary.opacity(0.12)))
            .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
    }
}

private struct Tab: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Card())
    }
}

private struct Note: View {
    @ObservedObject var store: ChatStore
    let chat: Chat
    /// Shorter, since you were only just there.
    var isRecent = false

    @State private var hovering = false

    var body: some View {
        Button { store.open(chat) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(chat.title).font(.system(size: 13, weight: .semibold)).lineLimit(isRecent ? 1 : 2).padding(.trailing, hasCross ? 20 : 0)
                HStack(spacing: 5) {
                    Circle().fill(dot).frame(width: 7, height: 7)
                    Text(status).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                if !isRecent, let detail = chat.detail { Text(detail).font(.system(size: 12)).lineLimit(3) }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, isRecent ? 7 : 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Card(lit: hovering || store.pointedAt == chat.id))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel("\(chat.title), \(status), \(chat.detail ?? "")")
        .accessibilityHint("Opens the chat")
        .overlay(alignment: .topTrailing) {
            if hasCross {
                Button { store.dismiss(chat) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(4)
                .help(isRecent ? "Remove from recent" : "Hide until something new happens")
                .accessibilityLabel("Hide \(chat.title)")
            }
        }
        .contextMenu {
            Button("Open Chat") { store.open(chat) }
            if hasCross { Button("Hide") { store.dismiss(chat) } }
        }
    }

    /// A working chat would come straight back.
    private var hasCross: Bool { chat.state != .working }

    private var dot: Color {
        switch chat.state {
        case .working: store.critter.colour
        case .resting: .secondary
        default: Palette.color(chat.state)
        }
    }

    private var status: String {
        let doing: String? = switch chat.state {
        case .working: (store.activities[chat.id] ?? .thinking).label
        case .resting: nil
        default: NewsDesk.heading(for: chat)
        }
        let time = Elapsed.short(since: isRecent ? chat.lastFocused ?? chat.since : chat.since)
        let left = time.map { $0 == "now" ? "left just now" : "left \($0) ago" }
        return [doing, chat.home.name, isRecent ? left : time].compactMap { $0 }.joined(separator: " · ")
    }
}
