import AppKit
import CritterCore
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The GIF in the README. One shot: you work in a chat while three others need you in turn, then you make your own critter.
/// The critter changes its look in front of you as it steps out, so nobody takes a look to mean a kind of message.
/// Each frame is drawn from the time alone, with the app's own views and invented chats.
@MainActor enum Film {
    static let size = CGSize(width: 760, height: 440)
    static let length = 36.8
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
    private static let floor: CGFloat = 1230
    private static let spacing: CGFloat = 54
    private static let ink = Color(hex: 0x3A2F55)

    private static let wide = shot(380, 220, 1), close = shot(515, 163, 1.55), list = shot(285, 260, 1.55)
    private static let camera = Track(start: wide, moves: [
        (2.5, 3.3, list), (5, 5.9, close), (8.7, 9.7, wide),
        (13.9, 14.7, close), (18.1, 19.1, wide),
        (22.2, 23, close), (25.4, 27, shot(380, 680, 1)),
        (32.4, 33.8, shot(380, floor - 90, 1)),
    ])
    private static let pointer = Track(start: Place(430, 290), moves: [
        (5.7, 6.4, Place(664, 124)), (7.4, 8, Place(530, 128)), (8.9, 9.6, Place(420, 334)),
        (15.5, 16.1, Place(664, 124)), (16.9, 17.5, Place(530, 128)), (18.2, 19, Place(215, 300)),
    ])

    private typealias Call = (chat: FilmChats.Name, from: Double, out: Double, noteAt: Double, opened: Double, leaves: Double)
    /// Each time another chat wants you. The critter waits until you've had time to see that it's out of sight.
    private static let calls: [Call] = [
        (.timer, 2.4, 5, 6.5, 8.3, 9.9), (.photos, 11.6, 14, 16.1, 17.7, 19.2), (.backup, 20.5, 22.3, 24, 99, 99),
    ]
    /// Who you'd have to ask for to get each critter, and for how long it stays.
    private static let wishes: [(design: Design, words: String, from: Double)] = {
        var start = 26.9
        return [(Design.frog, "a frog that catches flies"), (.robot, "a robot with a flashing lamp"), (.dragon, "a tiny dragon that breathes fire"),
                (.ghost, "a ghost with a lantern"), (.hedgehog, "a hedgehog in autumn")].map { wish in
            defer { start += 1.1 }
            return (wish.0, wish.1, start)
        }
    }()
    private static let captions: [(text: String, from: Double, to: Double)] = [
        ("You've got a lot of Claude chats going.", 0, 2.3),
        ("One needs you, but it's out of sight.", 2.6, 5),
        ("Critter steps out to tell you.", 5.2, 8.3),
        ("One click takes you straight there.", 8.5, 11.3),
        ("It tells you when a chat finishes.", 11.8, 14.2),
        ("Same critter, any look you like.", 14.5, 17.6),
        ("It tells you when one gets stuck too.", 20.7, 25.5),
    ]

    var body: some View {
        let shot = Self.camera.at(time), zoom = shot.second
        ZStack(alignment: .topLeading) {
            Color.clear
            Rectangle().fill(Color(hex: 0xC3B6DB)).frame(width: 3000, height: 1000).offset(x: -1000, y: Self.floor - 6)
            parade
            title
            if time > 25.4 { workshop }
            chatWindow.offset(x: Self.window.minX, y: Self.window.minY)
            if time < 26.4 { cursor }
        }
        .frame(width: Film.size.width, height: Film.size.height, alignment: .topLeading)
        .scaleEffect(zoom, anchor: .topLeading)
        .offset(x: Film.size.width / 2 - shot.first.first * zoom, y: Film.size.height / 2 - shot.first.second * zoom)
        .frame(width: Film.size.width, height: Film.size.height, alignment: .topLeading)
        .overlay(alignment: .bottom) { caption }
        .opacity(Track(start: 1.0, moves: [(36.4, 36.8, 0)]).at(time))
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
    private var call: Call? { Self.calls.last { time >= $0.from && time < $0.opened } }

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

    /// Far more chats than fit, so the ones that call are always out of sight.
    private static let titles: [(title: String, chat: FilmChats.Name?)] = [
        ("Speed up recipe search", .search), ("Plan the garden beds", nil), ("Budget for March", nil), ("Write the club newsletter", nil),
        ("Fix the login page", nil), ("Compare standing desks", nil), ("Translate the menu", nil), ("Tidy up old notes", nil),
        ("Name the podcast", nil), ("Book club questions", nil), ("Fix the oven timer", .timer), ("Learn some Italian", nil),
        ("Resize the banner", nil), ("Pack for the coast", nil), ("Clean up the spreadsheet", nil), ("Draft a thank you note", nil),
        ("Update the price list", nil), ("Quiz for Friday", nil), ("Sort holiday photos", .photos), ("Birthday invitation", nil),
        ("Weather widget", nil), ("Shorten my CV", nil), ("Check the train times", nil), ("Rename the files", nil),
        ("Explain this contract", nil), ("Weekly backup", .backup), ("Meal plan", nil),
    ]

    private var sidebar: some View {
        let row: CGFloat = 29
        func place(_ name: FilmChats.Name) -> CGFloat { CGFloat(Self.titles.firstIndex { $0.chat == name }!) * row }
        // Clicking scrolls the list to the chat, the way you'd have had to.
        let glide = Track(start: CGFloat(0), moves: Self.calls.map { ($0.opened, $0.opened + 0.7, place($0.chat)) }).at(time)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ForEach([0xFF5F57, 0xFEBC2E, 0x28C840], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 11, height: 11) }
            }
            .padding(.horizontal, 14).frame(height: 40)
            Color.clear.overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 7).fill(.black.opacity(0.07)).frame(height: row).padding(.horizontal, 8).offset(y: glide)
                    VStack(spacing: 0) {
                        ForEach(Self.titles, id: \.title) { item in
                            HStack(spacing: 8) {
                                light(item.chat)
                                Text(item.title).font(.system(size: 12)).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.leading, 16).frame(height: row)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .offset(y: -max(0, glide - 3 * row))
            }
            .clipped()
        }
        .overlay(alignment: .bottom) { arrow }
        .background(Color(hex: 0xF3F0EA))
    }

    /// Points at the chat that wants you, somewhere further down.
    @ViewBuilder private var arrow: some View {
        if let call {
            let shown = Track(start: CGFloat(0), moves: [(call.from, call.from + 0.3, 1)]).at(time)
            let bob = time < call.out + 0.6 ? 2.5 * abs(sin((time - call.from) * 5)) : 0
            HStack(spacing: 5) {
                Image(systemName: "arrow.down").font(.system(size: 11, weight: .bold)).offset(y: bob)
                Text(call.chat.state == .needsYou ? "1 needs you" : call.chat.state == .finished ? "1 finished" : "1 stopped").font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12).frame(height: 26)
            .background(Capsule().fill(Palette.color(call.chat.state)))
            .offset(y: 14 * (1 - shown) - 12)
            .frame(maxWidth: .infinity).frame(height: 64, alignment: .bottom)
            .background(LinearGradient(colors: [Color(hex: 0xF3F0EA).opacity(0), Color(hex: 0xF3F0EA), Color(hex: 0xF3F0EA)], startPoint: .top, endPoint: .bottom))
            .opacity(shown)
        }
    }

    /// A chat's light: grey and breathing while it works, then the colour of what it wants.
    private func light(_ name: FilmChats.Name?) -> some View {
        let wants = name.flatMap { name in Self.calls.first { $0.chat == name } }.map { time >= $0.from && time < $0.opened + 0.6 } ?? false
        // Whole steps, so the picture only changes a few times a second.
        let breath = 0.35 + 0.3 * abs(sin(Double(Int(time * 5)) / 5 * 2.4))
        return Circle().fill(wants ? Palette.color(name!.state) : .gray.opacity(name == .photos || name == nil ? 0.3 : breath)).frame(width: 8, height: 8)
    }

    private static let answer = (text: "Yes please, that's safer", from: 9.6, sent: 10.8)

    private var lines: [SampleChatView.Line] {
        guard opened == .timer, time >= Self.answer.sent else { return opened.lines }
        return opened.lines + [.you(Self.answer.text)] + (time > 11.2 ? [.claude("On it.")] : [])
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

    /// Out to meet you, off again once you've opened the chat, and then it peeks in.
    private static let steps: [(from: Double, to: Double, value: CGFloat)] = calls.flatMap { call -> [(from: Double, to: Double, value: CGFloat)] in
        // One that leans straightens up out of sight before it steps out.
        let hidden: CGFloat = call.chat == .backup ? 40 : 60
        return [(call.out + 0.2, call.out + 0.35, hidden), (call.out + 0.35, call.out + 0.95, 0), (call.leaves, call.leaves + 0.5, 60), (call.leaves + 0.7, call.leaves + 1.1, 40)]
    }

    private var critter: some View {
        let offset = Track(start: CGFloat(40), moves: Self.steps).at(time)
        let looks = [Design.claude, .pigeon, .cactus], turns = Self.calls.dropFirst().map { $0.out + 0.5 }
        let turned = turns.filter { time >= $0 }.count, design = looks[turned]
        let part = turned > 0 ? time - turns[turned - 1] : 1
        let isWalking = Self.steps.contains { $0.to - $0.from > 0.45 && time >= $0.from && time <= $0.to }
        let out = call.map { time - $0.out - 0.95 } ?? -1
        let isTipped = design.leans && offset >= 40 && !Self.calls.contains { (time >= $0.out + 0.35 && time < $0.leaves + 0.7) }
        let pose = isWalking ? CritterView.Pose.stepping(Int(time / 0.1)) : out > 0 ? .acting(out) : .standing
        return Group {
            if part < 1 {
                CellsView(cells: Self.dissolve(looks[turned - 1].cells(pose), into: design.cells(pose), part), cell: CritterView.cell)
            } else {
                CritterView(design: design, pose: pose)
            }
        }
            .rotationEffect(isTipped ? -Caller.lean.tilt : .zero, anchor: Caller.middle)
            .offset(y: isTipped ? Caller.lean.lift : 0)
            .frame(width: LookoutView.perch.width, height: LookoutView.perch.height, alignment: .bottom)
            .overlay(alignment: .topTrailing) {
                if let call, time > call.out + 0.35 { CountBadge(count: 1, colour: Palette.color(call.chat.state)) }
            }
            .padding(.trailing, LookoutView.border)
            .offset(x: offset)
    }

    // MARK: Make your own

    private var workshop: some View {
        let index = Self.wishes.lastIndex { time >= $0.from } ?? 0, wish = Self.wishes[index]
        let age = max(0, time - wish.from), part = (age - 0.1) / 0.35
        let now = wish.design.cells(.acting(age))
        let last = index > 0 ? Self.wishes[index - 1].design.cells(.waiting) : now.map { $0.map { _ in nil } }
        let shown = part >= 1 ? now : Self.dissolve(last, into: now, part)
        return VStack(spacing: 0) {
            Text("Make your own").font(.system(size: 36, weight: .bold, design: .rounded))
            Text("Describe it, and Claude draws it.").font(.system(size: 17, weight: .medium, design: .rounded)).opacity(0.8).padding(.top, 4)
            CellsView(cells: shown, cell: 10)
                .frame(width: 280, height: 196)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0xFDFCFA)))
                .padding(.top, 18)
            HStack(spacing: 1) {
                Text(wish.words.prefix(Int(age * 80) + 1))
                Rectangle().frame(width: 1.4, height: 18)
                Spacer()
                Image(systemName: "arrow.up.circle.fill").font(.system(size: 22)).foregroundStyle(Color(hex: 0xD97757))
            }
            .font(.system(size: 16)).foregroundStyle(.black)
            .padding(.leading, 18).padding(.trailing, 12)
            .frame(width: 380, height: 46)
            .background(RoundedRectangle(cornerRadius: 14).fill(.white))
            .padding(.top, 16)
        }
        .foregroundStyle(Self.ink)
        .frame(width: Film.size.width)
        .offset(y: 500)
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
                CritterView(design: design, pose: .acting(max(0, time - 31.9) + Double(index) * 0.7))
                Text(design.name == "Claude Critter" ? "Claude" : design.name).font(.system(size: 9, weight: .medium)).foregroundStyle(Color(hex: 0x4B3F66)).fixedSize()
            }
            .frame(width: Self.spacing)
            .offset(x: Film.size.width / 2 + (CGFloat(index) - CGFloat(Design.all.count) / 2) * Self.spacing, y: Self.floor - CritterView.size.height)
        }
    }

    private var title: some View {
        let shown = Track(start: CGFloat(0), moves: [(33.3, 34.1, 1)]).at(time)
        return VStack(spacing: 8) {
            Text("Critter").font(.system(size: 46, weight: .bold, design: .rounded))
            Text("Know which Claude chat needs you.").font(.system(size: 21, weight: .semibold, design: .rounded))
            Text("Pick your critter, or make your own.").font(.system(size: 15, weight: .medium, design: .rounded)).opacity(0.8)
        }
        .foregroundStyle(Self.ink)
        .frame(width: Film.size.width)
        .opacity(shown)
        .offset(y: Self.floor - 208 + 10 * (1 - shown))
    }
}

/// A critter as colours instead of letters, so two of them can mix.
private struct CellsView: View {
    let cells: [[Int?]]
    let cell: CGFloat

    var body: some View {
        Canvas { context, _ in
            for (y, row) in cells.enumerated() {
                for (x, paint) in row.enumerated() {
                    guard let paint else { continue }
                    context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)),
                                 with: .color(Color(hex: paint)), style: FillStyle(antialiased: false))
                }
            }
        }
        .frame(width: CGFloat(Design.width) * cell, height: CGFloat(Design.height) * cell)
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
