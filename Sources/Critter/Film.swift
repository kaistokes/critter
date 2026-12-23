import AppKit
import CritterCore
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The GIF in the README. One shot: you work in a chat while three others need you in turn, then everybody lines up.
/// The critter keeps turning into the next one as the story goes on.
/// Each frame is drawn from the time alone, with the app's own views and invented chats.
@MainActor enum Film {
    static let size = CGSize(width: 760, height: 440)
    static let length = 28.6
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
    private static let floor: CGFloat = 680
    private static let spacing: CGFloat = 54
    private static let ink = Color(hex: 0x3A2F55)

    private static let wide = shot(380, 220, 1), close = shot(515, 163, 1.55)
    private static let camera = Track(start: wide, moves: [
        (2.7, 3.7, close), (6.3, 7.3, wide),
        (10.1, 11.1, close), (13.1, 14.1, wide),
        (15.1, 16, close),
        // Pulls back on the way down, or it would cross nothing but blank page.
        (17.9, 19, shot(430, 380, 1.2)), (18.7, 19.9, shot(130, 663, 2.6)),
        (19.8, 24.4, shot(630, 663, 2.6)), (24.3, 25.6, shot(380, 590, 1)),
    ])
    private static let pointer = Track(start: Place(430, 290), moves: [
        (3.5, 4.2, Place(664, 124)), (5.3, 5.9, Place(530, 128)), (6.7, 7.4, Place(420, 334)),
        (10.9, 11.5, Place(664, 124)), (12.2, 12.8, Place(530, 128)), (13.4, 14.2, Place(215, 300)),
    ])

    /// Each time another chat wants you.
    private static let calls: [(chat: FilmChats.Name, from: Double, noteAt: Double, opened: Double)] = [
        (.timer, 2.1, 4.3, 6.2), (.photos, 9.4, 11.5, 13), (.backup, 14.8, 16.2, 99),
    ]
    /// Who the critter is from when on, and how far into its act it starts.
    private static let cast: [(design: Design, from: Double, skip: Double)] = [
        (.claude, -9, 0), (.frog, 4.7, 2), (.cat, 5.7, 0), (.penguin, 6.7, 0), (.dragon, 8.7, 0), (.axolotl, 11, 0.8), (.robot, 11.9, 0),
        (.bee, 12.7, 0), (.cactus, 14.1, 0), (.duck, 16.2, 0), (.hedgehog, 17, 1.6),
    ]
    private static let captions: [(text: String, from: Double, to: Double)] = [
        ("You're busy in one Claude chat.", 0, 2.2),
        ("Critter steps out when another one needs you.", 2.4, 6.2),
        ("One click takes you straight there.", 6.4, 9.3),
        ("It tells you when a chat finishes…", 9.5, 14.1),
        ("…or when one gets stuck.", 14.9, 18),
    ]

    var body: some View {
        let shot = Self.camera.at(time), zoom = shot.second
        ZStack(alignment: .topLeading) {
            Color.clear
            Rectangle().fill(Color(hex: 0xC3B6DB)).frame(width: 3000, height: 1000).offset(x: -1000, y: Self.floor - 6)
            parade
            title
            chatWindow.offset(x: Self.window.minX, y: Self.window.minY)
            if time < 18 { cursor }
        }
        .frame(width: Film.size.width, height: Film.size.height, alignment: .topLeading)
        .scaleEffect(zoom, anchor: .topLeading)
        .offset(x: Film.size.width / 2 - shot.first.first * zoom, y: Film.size.height / 2 - shot.first.second * zoom)
        .frame(width: Film.size.width, height: Film.size.height, alignment: .topLeading)
        .overlay(alignment: .bottom) { caption }
        .opacity(Track(start: 1.0, moves: [(28.2, 28.6, 0)]).at(time))
        .background(Color(hex: 0xDAD0EA))
        .clipped()
        .environment(\.colorScheme, .light)
    }

    /// Stays put while the camera moves.
    @ViewBuilder private var caption: some View {
        if let line = Self.captions.first(where: { time >= $0.from && time < $0.to }) {
            Text(line.text)
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 20).padding(.vertical, 9)
                .background(Capsule().fill(Self.ink))
                .opacity(line.from == 0 ? 1 : min(1, (time - line.from) / 0.2))
                .opacity(min(1, (line.to - time) / 0.2))
                .padding(.bottom, 20)
        }
    }

    // MARK: The chats

    private var opened: FilmChats.Name { Self.calls.last { time >= $0.opened }?.chat ?? .search }
    private var openedAt: Double { Self.calls.last { time >= $0.opened }?.opened ?? -9 }
    private var call: (chat: FilmChats.Name, from: Double, noteAt: Double, opened: Double)? { Self.calls.last { time >= $0.from && time < $0.opened } }

    private var chatWindow: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        return HStack(spacing: 0) {
            sidebar.frame(width: 176)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text(opened.title).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 20).frame(height: 40)
                Divider()
                // The new chat glides in, so it's clear you've moved.
                let arrival = Track(start: CGFloat(0), moves: [(openedAt, openedAt + 0.4, 1)]).at(time)
                SampleChatView(lines: lines, size: 12.5)
                    .padding(.leading, 20).padding(.trailing, 84).padding(.top, 16)
                    .offset(x: 40 * (1 - arrival)).opacity(arrival)
                Spacer(minLength: 0)
                reply.padding(.leading, 20).padding(.trailing, 84).padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: Self.window.width, height: Self.window.height)
        .background(Color(hex: 0xFDFCFA))
        .overlay(alignment: .topTrailing) { critter.offset(y: 60) }
        .clipShape(shape)
        .background(shape.fill(.black.opacity(0.14)).offset(y: 5))
        .overlay(shape.strokeBorder(.black.opacity(0.12)))
        .overlay(alignment: .topTrailing) { note }
    }

    private var sidebar: some View {
        let row: CGFloat = 32, names = FilmChats.Name.allCases
        let glide = Track(start: CGFloat(0), moves: Self.calls.map { ($0.opened, $0.opened + 0.35, CGFloat(names.firstIndex(of: $0.chat)!)) }).at(time)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ForEach([0xFF5F57, 0xFEBC2E, 0x28C840], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 11, height: 11) }
            }
            .padding(.horizontal, 14).frame(height: 40)
            Text("Your chats").font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 6)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 7).fill(.black.opacity(0.07)).frame(height: row).padding(.horizontal, 8).offset(y: glide * row)
                VStack(spacing: 0) {
                    ForEach(names, id: \.self) { name in
                        HStack(spacing: 8) {
                            light(name)
                            Text(name.title).font(.system(size: 12, weight: call?.chat == name ? .semibold : .regular)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.leading, 16).frame(height: row)
                    }
                }
            }
            Spacer()
        }
        .background(Color(hex: 0xF3F0EA))
    }

    /// A chat's light: grey and breathing while it works, then the colour of what it wants.
    private func light(_ name: FilmChats.Name) -> some View {
        let started = Self.calls.first { $0.chat == name }
        let wants = started.map { time >= $0.from && time < $0.opened } ?? false
        let ring = started.map { (time - $0.from) / 0.7 } ?? -1
        // Whole steps, so the picture only changes a few times a second.
        let breath = 0.35 + 0.3 * abs(sin(Double(Int(time * 5)) / 5 * 2.4))
        let isDone = name == .photos && time > 13
        return Circle().fill(wants ? Palette.color(name.state) : .gray.opacity(isDone ? 0.3 : breath)).frame(width: 8, height: 8)
            .overlay {
                if (0...1).contains(ring) {
                    Circle().stroke(Palette.color(name.state).opacity(1 - ring), lineWidth: 2).scaleEffect(1 + 2.4 * ring)
                }
            }
    }

    private static let answer = (text: "Yes please, that's safer", from: 7.3, sent: 8.5)

    private var lines: [SampleChatView.Line] {
        guard opened == .timer, time >= Self.answer.sent else { return opened.lines }
        return opened.lines + [.you(Self.answer.text)] + (time > 9 ? [.claude("On it.")] : [])
    }

    private var reply: some View {
        let typing: (text: String, from: Double, end: Double)? = switch opened {
        case .search: ("Show the best rated ones first", 0.3, 99)
        case .timer where time < Self.answer.sent: (Self.answer.text, Self.answer.from, Self.answer.sent)
        default: nil
        }
        let typed = typing.map { String($0.text.prefix(max(0, Int((time - $0.from) * 22)))) } ?? ""
        return RoundedRectangle(cornerRadius: 12).strokeBorder(.black.opacity(0.14)).frame(height: 38)
            .overlay(alignment: .leading) {
                HStack(spacing: 1) {
                    if typed.isEmpty { Text("Reply…").foregroundStyle(.tertiary) } else {
                        Text(typed)
                        Rectangle().fill(.black).frame(width: 1.2, height: 15)
                    }
                }
                .font(.system(size: 12.5)).padding(.leading, 13)
            }
    }

    // MARK: The critter

    /// Out to meet you, and back once you've opened the chat.
    private static let steps: [(from: Double, to: Double, value: CGFloat)] = calls.flatMap { call -> [(from: Double, to: Double, value: CGFloat)] in
        // One that leans straightens up out of sight before it steps out.
        let hidden: CGFloat = call.chat == .timer ? 60 : 40
        return [(call.from + 0.2, call.from + 0.35, hidden), (call.from + 0.35, call.from + 0.95, 0), (call.opened + 0.4, call.opened + 0.9, 40)]
    }

    private var critter: some View {
        let index = Self.cast.lastIndex { time >= $0.from }!, now = Self.cast[index]
        let part = (time - now.from) / 0.4
        let isWalking = Self.steps.contains { $0.to - $0.from > 0.2 && time >= $0.from && time <= $0.to }
        let isOut = call.map { time > $0.from + 0.95 } ?? false
        let isTipped = now.design.leans && time < Self.calls[0].from + 0.35
        func grid(_ member: (design: Design, from: Double, skip: Double)) -> [[Int?]] {
            let start = max(member.from, call.map { $0.from + 0.95 } ?? 0)
            return member.design.cells(isWalking ? .stepping(Int(time / 0.1)) : isOut ? .acting(max(0, time - start) + member.skip) : .standing)
        }
        return CellsView(cells: index > 0 && part < 1 ? Self.dissolve(grid(Self.cast[index - 1]), into: grid(now), part) : grid(now))
            .rotationEffect(isTipped ? -Caller.lean.tilt : .zero, anchor: Caller.middle)
            .offset(y: isTipped ? Caller.lean.lift : 0)
            .frame(width: LookoutView.perch.width, height: LookoutView.perch.height, alignment: .bottom)
            .overlay(alignment: .topTrailing) {
                if let call, time > call.from + 0.35 { CountBadge(count: 1, colour: Palette.color(call.chat.state)) }
            }
            .padding(.trailing, LookoutView.border)
            .offset(x: Track(start: CGFloat(40), moves: Self.steps).at(time))
    }

    /// Sweeps up from the feet, with a ragged edge, one cell at a time.
    private static func dissolve(_ old: [[Int?]], into new: [[Int?]], _ part: Double) -> [[Int?]] {
        old.indices.map { y in
            old[y].indices.map { x in
                let ragged = Double((x * 73 + y * 151 + x * y * 31) % 97) / 97
                let turn = 0.6 * Double(old.count - 1 - y) / Double(old.count - 1) + 0.4 * ragged
                return part > turn ? new[y][x] : old[y][x]
            }
        }
    }

    @ViewBuilder private var note: some View {
        if let call, time > call.noteAt {
            let shown = Track(start: CGFloat(0), moves: [(call.noteAt, call.noteAt + 0.25, 1)]).at(time)
            Note(store: FilmChats.store(pointingAt: time > call.opened - 0.6 ? call.chat : nil), chat: call.chat.chat)
                .frame(width: LookoutView.noteWidth)
                .opacity(shown)
                .offset(x: -LookoutView.border - LookoutView.perch.width - LookoutView.gap + 12 * (1 - shown), y: 60)
        }
    }

    private var cursor: some View {
        let place = Self.pointer.at(time), x = place.first, y = place.second
        let ripple = Self.calls.map { (time - $0.opened) / 0.4 }.first { (0...1).contains($0) }, tip = NSCursor.arrow.hotSpot
        return ZStack(alignment: .topLeading) {
            if let ripple {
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
        let shown = Track(start: CGFloat(0), moves: [(25.1, 25.9, 1)]).at(time)
        return VStack(spacing: 8) {
            Text("Critter").font(.system(size: 46, weight: .bold, design: .rounded))
            Text("Know which Claude chat needs you.").font(.system(size: 21, weight: .semibold, design: .rounded))
            Text("Pick your critter, or make your own.").font(.system(size: 15, weight: .medium, design: .rounded)).opacity(0.8)
        }
        .foregroundStyle(Self.ink)
        .frame(width: Film.size.width)
        .opacity(shown)
        .offset(y: 472 + 10 * (1 - shown))
    }
}

/// A critter as colours instead of letters, so two of them can mix.
private struct CellsView: View {
    let cells: [[Int?]]

    var body: some View {
        Canvas { context, _ in
            let cell = CritterView.cell
            for (y, row) in cells.enumerated() {
                for (x, paint) in row.enumerated() {
                    guard let paint else { continue }
                    context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)),
                                 with: .color(Color(hex: paint)), style: FillStyle(antialiased: false))
                }
            }
        }
        .frame(width: CritterView.size.width, height: CritterView.size.height)
    }
}

private extension Design {
    func cells(_ pose: CritterView.Pose) -> [[Int?]] {
        let rows = rows(pose)
        let blank = [[Int?]](repeating: [Int?](repeating: nil, count: Self.width), count: Self.height - rows.count)
        return blank + rows.map { row in
            let paints = row.map { self.paints[$0] }
            return paints + [Int?](repeating: nil, count: Self.width - paints.count)
        }
    }
}

@MainActor private enum FilmChats {
    enum Name: String, CaseIterable {
        case search, timer, photos, backup

        var title: String {
            switch self {
            case .search: "Speed up recipe search"
            case .timer: "Fix the oven timer"
            case .photos: "Sort holiday photos"
            case .backup: "Weekly backup"
            }
        }

        var state: ChatState {
            switch self {
            case .search: .working
            case .timer: .needsYou
            case .photos: .finished
            case .backup: .failed
            }
        }

        private var detail: String {
            switch self {
            case .search: ""
            case .timer: "Should it also ring when the oven door is open?"
            case .photos: "All 214 photos are sorted into 9 places"
            case .backup: "The backup drive isn't plugged in"
            }
        }

        var lines: [SampleChatView.Line] {
            switch self {
            case .search: [
                .you("Searching my recipes takes ages. Can you speed it up?"),
                .claude("Yes. Every search was reading all 2,400 recipes. I'm building an index, so it only looks at the ones that match."),
                .you("Great. Keep the spelling fixes working too"),
                .claude("Will do. “Tomatoe” still finds tomato soup."),
            ]
            case .timer: [
                .you("The oven timer goes off a minute early. Can you fix it?"),
                .claude("Found it. It rounded down, so a 12 minute bake rang at 11. It counts in seconds now."),
                .claude("Should it also ring when the oven door is open?"),
            ]
            case .photos: [
                .you("Can you sort my holiday photos by place?"),
                .claude("All 214 photos are sorted into 9 places. Lisbon has the most, with 61."),
                .claude("I put 6 blurry ones in their own folder, so you can check them before you delete any."),
            ]
            case .backup: []
            }
        }

        var chat: Chat {
            let fields = ["sessionId": rawValue, "title": title, "cwd": "/demo/home"]
            var chat = Chat(app: (try? JSONSerialization.data(withJSONObject: fields)).flatMap(AppRecord.init(data:)), live: nil)!
            (chat.state, chat.since, chat.detail) = (state, .distantFuture, detail)
            return chat
        }
    }

    static func store(pointingAt name: Name?) -> ChatStore {
        let store = ChatStore()
        store.pointedAt = name?.rawValue
        return store
    }
}
