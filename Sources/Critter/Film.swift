import AppKit
import CritterCore
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The GIF in the README. One shot: a chat, the critter that interrupts it, a few of its friends, then everybody.
/// Each frame is drawn from the time alone, with the app's own views and invented chats.
@MainActor enum Film {
    static let size = CGSize(width: 760, height: 400)
    static let length = 29.0
    private static let rate = 20.0
    private static let scale: CGFloat = 1.5

    static func write(to file: URL) throws {
        var frames: [(image: CGImage, bytes: Data, count: Int)] = []
        for index in 0..<Int(length * rate) {
            try autoreleasepool {
                let renderer = ImageRenderer(content: FilmFrame(time: Double(index) / rate))
                renderer.scale = scale
                guard let image = renderer.cgImage, let bytes = image.dataProvider?.data as Data? else { throw CocoaError(.fileWriteUnknown) }
                // A still moment becomes one long frame, which keeps the file small.
                if frames.last?.bytes == bytes { frames[frames.count - 1].count += 1 } else { frames.append((image, bytes, 1)) }
            }
        }
        guard let gif = CGImageDestinationCreateWithURL(file as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for frame in frames {
            let delay = [kCGImagePropertyGIFUnclampedDelayTime: Double(frame.count) / rate]
            CGImageDestinationAddImage(gif, frame.image, [kCGImagePropertyGIFDictionary: delay] as CFDictionary)
        }
        guard CGImageDestinationFinalize(gif) else { throw CocoaError(.fileWriteUnknown) }
    }
}

/// Goes from one value to the next, slowing at both ends, and holds still between.
private struct Track<Value: VectorArithmetic> {
    let start: Value
    let moves: [(from: Double, to: Double, value: Value)]

    func at(_ time: Double) -> Value {
        var value = start
        for move in moves where time > move.from {
            let part = min(1, (time - move.from) / (move.to - move.from))
            var step = move.value - value
            step.scale(by: part * part * part * (part * (part * 6 - 15) + 10))
            value += step
        }
        return value
    }
}

private struct FilmFrame: View {
    let time: Double

    private typealias Place = AnimatablePair<CGFloat, CGFloat>
    private typealias Shot = AnimatablePair<Place, CGFloat>
    private static func shot(_ x: CGFloat, _ y: CGFloat, _ zoom: CGFloat) -> Shot { Shot(Place(x, y), zoom) }

    private static let window = CGRect(x: 60, y: 30, width: 640, height: 330)
    private static let floor: CGFloat = 620
    private static let spacing: CGFloat = 54
    private static let clicked = 7.2

    private static let camera = Track(start: shot(380, 195, 1), moves: [
        (1.3, 2.7, shot(590, 130, 2)),
        (4.3, 5.2, shot(500, 150, 1.6)),
        (7.4, 8.4, shot(380, 195, 1)),
        (10.2, 11.4, shot(640, 118, 2.6)),
        // Pulls back on the way down, or it would cross nothing but blank page.
        (17.9, 19, shot(430, 350, 1.2)),
        (18.7, 19.9, shot(130, 603, 2.6)),
        (19.8, 25.2, shot(630, 603, 2.6)),
        (25.1, 26.4, shot(380, 568, 1)),
    ])
    private static let pointer = Track(start: Place(330, 250), moves: [
        (4.4, 5.2, Place(664, 124)),
        (6.2, 6.9, Place(520, 128)),
        (7.8, 8.6, Place(330, 330)),
    ])

    /// Who steps out at the window's edge, when, and how far into its act it starts.
    private static let guests: [(design: Design, state: ChatState, from: Double, to: Double, skip: Double)] = [
        (.frog, .finished, 11, 13.5, 2.2), (.dragon, .failed, 13.5, 16, 0.4), (.cactus, .needsYou, 16, 18.6, 0.6),
    ]

    var body: some View {
        let shot = Self.camera.at(time), zoom = shot.second
        ZStack(alignment: .topLeading) {
            Color.clear
            Rectangle().fill(Color(hex: 0xC3B6DB)).frame(width: 3000, height: 1000).offset(x: -1000, y: Self.floor - 6)
            parade
            title
            chatWindow.offset(x: Self.window.minX, y: Self.window.minY)
            if time < 10 { cursor }
        }
        .frame(width: Film.size.width, height: Film.size.height, alignment: .topLeading)
        .scaleEffect(zoom, anchor: .topLeading)
        .offset(x: Film.size.width / 2 - shot.first.first * zoom, y: Film.size.height / 2 - shot.first.second * zoom)
        .frame(width: Film.size.width, height: Film.size.height, alignment: .topLeading)
        .opacity(Track(start: 1.0, moves: [(28.6, 29, 0)]).at(time))
        .background(Color(hex: 0xDAD0EA))
        .clipped()
        .environment(\.colorScheme, .light)
    }

    // MARK: The chat

    private var isOpened: Bool { time >= Self.clicked }

    private var chatWindow: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ForEach([0xFF5F57, 0xFEBC2E, 0x28C840], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 11, height: 11) }
                Text(isOpened ? FilmChats.timer.title : "Speed up the search index").font(.system(size: 13, weight: .semibold)).padding(.leading, 10)
            }
            .padding(.horizontal, 14).frame(height: 40)
            Divider()
            SampleChatView(lines: isOpened ? FilmChats.timerLines : FilmChats.searchLines, size: 13)
                .padding(.leading, 60).padding(.trailing, 100).padding(.top, 18)
            Spacer(minLength: 0)
            RoundedRectangle(cornerRadius: 12).strokeBorder(.black.opacity(0.12)).frame(height: 40)
                .overlay(alignment: .leading) { Text("Reply…").font(.system(size: 13)).foregroundStyle(.tertiary).padding(.leading, 14) }
                .padding(.leading, 60).padding(.trailing, 100).padding(.bottom, 18)
        }
        .frame(width: Self.window.width, height: Self.window.height)
        .background(Color(hex: 0xFDFCFA))
        .overlay(alignment: .topTrailing) { visitor.offset(y: 60) }
        .clipShape(shape)
        .background(shape.fill(.black.opacity(0.14)).offset(y: 5))
        .overlay(shape.strokeBorder(.black.opacity(0.12)))
        .overlay(alignment: .topTrailing) { note }
    }

    @ViewBuilder private var visitor: some View {
        if time < 11 {
            // It peeks, ducks out of sight to straighten up, steps out, and hides again once you've opened its chat.
            let slide = Track(start: CGFloat(40), moves: [(1.2, 1.35, 60), (1.35, 1.95, 0), (7.6, 8, 60), (8, 8.25, 40), (10.7, 11, 60)]).at(time)
            person(.claude, .needsYou, slide: slide, walks: (1.35...1.95).contains(time) || (7.6...8).contains(time),
                   tipped: time < 1.35 || time > 8, acted: isOpened ? nil : time - 1.95, counted: time > 1.35 && !isOpened)
        } else if let guest = Self.guests.first(where: { time < $0.to }) {
            let out = guest.from + 0.5, back = guest.to - 0.4
            let slide = Track(start: CGFloat(60), moves: [(guest.from, out, 0), (back, guest.to, 60)]).at(time)
            person(guest.design, guest.state, slide: slide, walks: time < out || time > back, tipped: false, acted: time - out + guest.skip, counted: true)
        }
    }

    private func person(_ design: Design, _ state: ChatState, slide: CGFloat, walks: Bool, tipped: Bool, acted: Double?, counted: Bool) -> some View {
        let pose: CritterView.Pose = walks ? .stepping(Int(time / 0.1)) : acted.flatMap { $0 >= 0 ? .acting($0) : nil } ?? .standing
        return CritterView(design: design, pose: pose)
            .rotationEffect(tipped ? -Caller.lean.tilt : .zero, anchor: Caller.middle)
            .offset(y: tipped ? Caller.lean.lift : 0)
            .frame(width: LookoutView.perch.width, height: LookoutView.perch.height, alignment: .bottom)
            .overlay(alignment: .topTrailing) { if counted { CountBadge(count: 1, colour: Palette.color(state)) } }
            .padding(.trailing, LookoutView.border)
            .offset(x: slide)
    }

    @ViewBuilder private var note: some View {
        let shown = Track(start: CGFloat(0), moves: [(5.1, 5.35, 1)]).at(time)
        if shown > 0, !isOpened {
            Note(store: FilmChats.store(isPointing: time > 6.6), chat: FilmChats.timer)
                .frame(width: LookoutView.noteWidth)
                .opacity(shown)
                .offset(x: -LookoutView.border - LookoutView.perch.width - LookoutView.gap + 12 * (1 - shown), y: 60)
        }
    }

    private var cursor: some View {
        let place = Self.pointer.at(time), x = place.first, y = place.second
        let ripple = (time - Self.clicked) / 0.4, tip = NSCursor.arrow.hotSpot
        return ZStack(alignment: .topLeading) {
            if (0...1).contains(ripple) {
                Circle().strokeBorder(.black.opacity(0.35 * (1 - ripple)), lineWidth: 2)
                    .frame(width: 40, height: 40).scaleEffect(0.3 + 0.7 * ripple).offset(x: x - 20, y: y - 20)
            }
            Image(nsImage: NSCursor.arrow.image).offset(x: x - tip.x, y: y - tip.y)
        }
    }

    // MARK: Everybody

    private var parade: some View {
        ForEach(Array(Design.all.enumerated()), id: \.element.id) { index, design in
            VStack(spacing: 5) {
                CritterView(design: design, pose: .acting(max(0, time - 17) + Double(index) * 0.7))
                Text(design.name == "Claude Critter" ? "Claude" : design.name).font(.system(size: 9, weight: .medium)).foregroundStyle(Color(hex: 0x4B3F66)).fixedSize()
            }
            .frame(width: Self.spacing)
            .offset(x: Film.size.width / 2 + (CGFloat(index) - CGFloat(Design.all.count) / 2) * Self.spacing, y: Self.floor - CritterView.size.height)
        }
    }

    private var title: some View {
        let shown = Track(start: CGFloat(0), moves: [(25.9, 26.7, 1)]).at(time)
        return VStack(spacing: 6) {
            Text("Critter").font(.system(size: 44, weight: .bold, design: .rounded))
            Text("Pick yours, or make your own.").font(.system(size: 18, weight: .medium, design: .rounded))
        }
        .foregroundStyle(Color(hex: 0x3A2F55))
        .frame(width: Film.size.width)
        .opacity(shown)
        .offset(y: 448 + 10 * (1 - shown))
    }
}

@MainActor private enum FilmChats {
    static let timer: Chat = {
        let fields = ["sessionId": "timer", "title": "Fix the oven timer", "cwd": "/demo/recipes"]
        var chat = Chat(app: (try? JSONSerialization.data(withJSONObject: fields)).flatMap(AppRecord.init(data:)), live: nil)!
        (chat.state, chat.since, chat.detail) = (.needsYou, .distantFuture, "Should it also ring when the oven door is open?")
        return chat
    }()

    static let searchLines: [SampleChatView.Line] = [
        .you("Searching my recipes takes ages. Can you speed it up?"),
        .claude("Yes. Every search was reading all 2,400 recipes from the start. I'm building an index, so it only looks at the ones that match."),
        .you("Great. Keep the spelling fixes working too"),
        .claude("Will do. “Tomatoe” still finds tomato soup. I'm running the tests now."),
    ]
    static let timerLines: [SampleChatView.Line] = [
        .you("The oven timer goes off a minute early. Can you fix it?"),
        .claude("Found it. The timer rounded down to the nearest minute, so a 12 minute bake rang at 11. It counts in seconds now, and I added a test."),
        .claude("One question before I finish. Should it also ring when the oven door is open?"),
    ]

    static func store(isPointing: Bool) -> ChatStore {
        let store = ChatStore()
        store.pointedAt = isPointing ? timer.id : nil
        return store
    }
}
