import AppKit
import SwiftUI

/// What the studio's window shows. It looks at the folder every second, since Claude can change it at any time.
@MainActor final class Studio: ObservableObject {
    @Published private(set) var entries: [StudioFolder.Entry] = []
    @Published private(set) var messages: [StudioFolder.Message] = []
    @Published private(set) var claude = StudioFolder.Claude.away
    /// When Claude was opened with a prompt that may still be waiting for Return.
    @Published private(set) var openedClaude: Date?
    @Published var problem: String?
    /// Nil to start a new critter.
    @Published var picked: String?
    @Published var words = ""

    let folder: StudioFolder
    private let use: (Design) -> Void
    private let ownChanged: () -> Void
    private let openLink: (URL) -> Bool
    private var timer: Timer?

    init(folder: StudioFolder = .standard, use: @escaping (Design) -> Void, ownChanged: @escaping () -> Void,
         openLink: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) }) {
        (self.folder, self.use, self.ownChanged, self.openLink) = (folder, use, ownChanged, openLink)
    }

    var entry: StudioFolder.Entry? { entries.first { $0.id == picked } }

    func start() {
        attempt { try folder.prepare() }
        refresh()
        if picked == nil { picked = entries.last?.id }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        let new = folder.entries()
        if new.map(\.id) != entries.map(\.id) || new.map(\.changed) != entries.map(\.changed) {
            let known = Set(entries.map(\.id))
            // Claude's newest drawing comes up by itself, unless you're in the middle of saying something about another.
            if !entries.isEmpty || picked == nil, words.isEmpty, let fresh = new.first(where: { !$0.isMine && !known.contains($0.id) }) {
                picked = fresh.id
            }
            entries = new
            if picked != nil, entry == nil { picked = entries.last?.id }
        }
        let said = folder.messages()
        if said != messages { messages = said }
        let now = folder.claude()
        if now != claude { claude = now }
        if claude != .away || openedClaude.map({ Date().timeIntervalSince($0) > 180 }) == true, openedClaude != nil { openedClaude = nil }
    }

    /// Reaches Claude straight away if a chat is listening, and opens one if not.
    func send() {
        let text = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        attempt {
            try folder.add(.init(from: .you, text: text, about: picked))
            words = ""
        }
        refresh()
        if claude == .away, openedClaude == nil { openClaude() }
    }

    private var request: String {
        let unheard = folder.unheard()
        guard !unheard.isEmpty else { return "Ask me what I'd like it to be." }
        return unheard.map { message in (message.about.map { "About \($0): " } ?? "") + message.text }.joined(separator: "\n")
    }

    /// Claude's desktop app fills in the prompt and the folder. You press Return, so nothing is sent for you.
    func openClaude() {
        var link = URLComponents(string: "claude://code/new")!
        link.queryItems = [URLQueryItem(name: "q", value: StudioGuide.prompt(request)), URLQueryItem(name: "folder", value: folder.root.path)]
        // `URLComponents` leaves a plus alone, and Claude would read it as a space.
        link.percentEncodedQuery = link.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        if let url = link.url, openLink(url) {
            openedClaude = Date()
        } else {
            copyPrompt()
            problem = "Claude's app didn't open, so the prompt is on your clipboard. Paste it into Claude Code."
        }
    }

    func copyPrompt() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("Work in the folder \(folder.root.path)\n\n" + StudioGuide.prompt(request), forType: .string)
    }

    func useCritter() {
        guard let entry, let design = entry.design else { return }
        if entry.isMine { return use(design) }
        attempt {
            let kept = try folder.keep(entry)
            try folder.add(.init(from: .you, text: "I pressed Use This Critter. I'm happy with it.", about: entry.id))
            ownChanged()
            use(kept)
        }
        refresh()
    }

    func remove(_ entry: StudioFolder.Entry) {
        attempt { try folder.remove(entry) }
        if entry.isMine { ownChanged() }
        refresh()
    }

    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { problem = error.localizedDescription }
    }
}

final class StudioWindow: NSObject, NSWindowDelegate {
    private let studio: Studio
    private var window: NSWindow?

    @MainActor init(studio: Studio) { self.studio = studio }

    @MainActor func show() {
        if window == nil {
            let made = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 940, height: 640),
                                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            made.title = "Critter Studio"
            made.isReleasedWhenClosed = false
            made.contentMinSize = NSSize(width: 820, height: 560)
            made.contentView = NSHostingView(rootView: StudioView(studio: studio))
            made.delegate = self
            made.center()
            made.setFrameAutosaveName("studio")
            window = made
        }
        Self.addEditMenu()
        studio.start()
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) { MainActor.assumeIsolated { studio.stop() } }

    /// A menu bar app starts with no menus, and without them ⌘V and ⌘W do nothing.
    @MainActor private static func addEditMenu() {
        guard NSApp.mainMenu == nil else { return }
        func menu(_ title: String, _ items: [(String, Selector, String)]) -> NSMenuItem {
            let holder = NSMenuItem(), menu = NSMenu(title: title)
            for (name, action, key) in items { menu.addItem(withTitle: name, action: action, keyEquivalent: key) }
            holder.submenu = menu
            return holder
        }
        let bar = NSMenu()
        bar.addItem(menu("Critter", [("Close Window", #selector(NSWindow.performClose(_:)), "w"), ("Quit Critter", #selector(NSApplication.terminate(_:)), "q")]))
        bar.addItem(menu("Edit", [("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"), ("Cut", #selector(NSText.cut(_:)), "x"),
                                  ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"),
                                  ("Select All", #selector(NSText.selectAll(_:)), "a")]))
        NSApp.mainMenu = bar
    }
}
