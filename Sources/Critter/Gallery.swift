import AppKit
import SwiftUI

/// Every critter in an ordinary window, to judge the artwork.
final class Gallery: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        let menu = NSMenu()
        menu.addItem(withTitle: "Critter", action: nil, keyEquivalent: "").submenu = {
            let app = NSMenu()
            app.addItem(withTitle: "Close Gallery", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
            app.addItem(withTitle: "Quit Critter", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            return app
        }()
        NSApp.mainMenu = menu

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 830),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Critter Gallery"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: GalleryView())
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        self.window = window
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

private enum Act: String, CaseIterable {
    case standing = "Standing", waiting = "Waiting", walking = "Walking", asleep = "Asleep", peeking = "Peeking", steppingOut = "Stepping out"

    /// Only these leave it open whether a chat is waiting.
    var asksWhetherWaiting: Bool { self == .peeking || self == .steppingOut }
}

private struct GalleryView: View {
    /// Remembered, so a rebuilt gallery opens where you left it.
    @AppStorage("gallery.act") private var act = Act.standing
    @AppStorage("gallery.side") private var side = Lookout.Side.right
    @AppStorage("gallery.dark") private var isDark = false
    @AppStorage("gallery.waiting") private var hasWaiting = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Picker("Pose", selection: $act) { ForEach(Act.allCases, id: \.self) { Text($0.rawValue) } }
                    .pickerStyle(.segmented)
                Toggle("Chat waiting", isOn: $hasWaiting).disabled(!act.asksWhetherWaiting)
                Picker("Edge", selection: $side) {
                    Text("Left").tag(Lookout.Side.left)
                    Text("Right").tag(Lookout.Side.right)
                }
                .pickerStyle(.segmented)
                Toggle("Dark", isOn: $isDark).toggleStyle(.switch)
            }
            .fixedSize()
            .padding(12)
            Divider()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 235), spacing: 16)], spacing: 16) {
                    ForEach(Design.all) { Exhibit(design: $0, act: act, side: side, hasWaiting: hasWaiting) }
                }
                .padding(16)
            }
        }
        .frame(minWidth: 1020, minHeight: 400)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(isDark ? .dark : .light)
    }
}

/// One critter, large, at its real size and in the menu bar.
private struct Exhibit: View {
    let design: Design
    let act: Act
    let side: Lookout.Side
    let hasWaiting: Bool

    private var isWaiting: Bool { act == .waiting || act.asksWhetherWaiting && hasWaiting }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(design.name).font(.headline)
            ZStack(alignment: side == .right ? .bottomTrailing : .bottomLeading) {
                Edge(design: design, act: act, side: side, isWaiting: isWaiting).magnified(by: 3)
            }
            .frame(maxWidth: .infinity, minHeight: 234, alignment: side == .right ? .bottomTrailing : .bottomLeading)
            .modifier(Backdrop())
            HStack(spacing: 8) {
                Edge(design: design, act: act, side: side, isWaiting: isWaiting)
                    .frame(maxWidth: .infinity, minHeight: 92, alignment: side == .right ? .bottomTrailing : .bottomLeading)
                    .modifier(Backdrop())
                HStack(spacing: 0) {
                    if let picture = MenuBarItem.picture(design, isWaiting ? .waiting : .standing) { Image(nsImage: picture) }
                    if isWaiting { Text(" 1").font(.system(size: 13)) }
                }
                .frame(width: 90, height: 92)
                .modifier(Backdrop())
            }
        }
    }
}

/// The side of a window, with a critter at it. Everything but the walk is the critter the app shows.
private struct Edge: View {
    private static let pause: TimeInterval = 1.8

    let design: Design
    let act: Act
    let side: Lookout.Side
    let isWaiting: Bool
    @State private var isOut = false

    var body: some View {
        Group {
            if act == .walking {
                TimelineView(.periodic(from: .now, by: Caller.step)) { tick in
                    CritterView(design: design, pose: .stepping(Caller.half(at: tick.date)))
                        .scaleEffect(x: side == .right ? 1 : -1)
                        .frame(width: LookoutView.perch.width, height: LookoutView.perch.height, alignment: .bottom)
                }
            } else {
                Caller(design: design, count: isWaiting ? 1 : 0, colour: Palette.color(.needsYou), spot: spot, side: side, isDozing: act == .asleep)
            }
        }
        .padding(LookoutView.border)
        .task(id: act) {
            isOut = false
            while act == .steppingOut, (try? await Task.sleep(for: .seconds(Self.pause))) != nil { isOut.toggle() }
        }
    }

    private var spot: LookoutView.Spot {
        switch act {
        case .peeking: .peeking
        case .steppingOut: isOut ? .out : .peeking
        case .standing, .waiting, .walking, .asleep: .out
        }
    }
}

private struct Backdrop: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.background(Color(hex: scheme == .dark ? 0x262624 : 0xFAF9F5)).clipped()
            .overlay(Rectangle().strokeBorder(Color.primary.opacity(0.15)))
    }
}

private extension View {
    /// Unlike `scaleEffect`, this also takes up the room.
    func magnified(by factor: CGFloat) -> some View {
        let size = CGSize(width: LookoutView.perch.width + 2 * LookoutView.border, height: LookoutView.perch.height + 2 * LookoutView.border)
        return scaleEffect(factor).frame(width: size.width * factor, height: size.height * factor)
    }
}
