import AppKit
import CritterCore
import SwiftUI

/// The critter in the menu bar, with how many chats are waiting. Critter has no Dock icon, so its settings live here.
final class MenuBarItem: NSObject, NSMenuDelegate {
    var canReadChats = true
    var notificationsDenied = false

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let shortcut: Shortcut
    private let store: ChatStore
    private let next: () -> Chat?
    private let choose: (Design) -> Void
    private let openNext: () -> Void
    private let animate: (Bool) -> Void
    private let dawdle: (Bool) -> Void
    private let openStudio: () -> Void
    /// Which picture is up, so it's only drawn again when it changes.
    private var shown = ""

    init(store: ChatStore, shortcut: Shortcut, next: @escaping () -> Chat?, openNext: @escaping () -> Void,
         choose: @escaping (Design) -> Void,
         animate: @escaping (Bool) -> Void = { _ in }, dawdle: @escaping (Bool) -> Void = { _ in },
         openStudio: @escaping () -> Void = {}) {
        self.store = store
        self.choose = choose
        self.shortcut = shortcut
        self.next = next
        self.openNext = openNext
        self.animate = animate
        self.dawdle = dawdle
        self.openStudio = openStudio
        super.init()
        item.autosaveName = "critter"
        item.button?.imagePosition = .imageLeading
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        show(waiting: 0)
    }

    /// For when somebody else is picked, or the same one was redrawn.
    func critterChanged(waiting: Int) {
        shown = ""
        show(waiting: waiting)
    }

    func show(waiting: Int) {
        let look = store.critter.id + (waiting > 0 ? " waiting" : "")
        if look != shown {
            shown = look
            item.button?.image = MainActor.assumeIsolated { Self.picture(store.critter, waiting > 0 ? .waiting : .standing) }
        }
        item.button?.title = waiting == 0 ? "" : " \(waiting)"
        item.button?.setAccessibilityLabel(waiting == 0 ? "Critter" : "Critter, \(waiting) waiting")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !canReadChats { menu.addItem(note("Can't find any Claude chats on this Mac")) }
        if let chat = next() {
            let entry = add("Open “\(chat.title)”", #selector(open), to: menu)
            (entry.keyEquivalent, entry.keyEquivalentModifierMask) = shortcut.choice.menuKey
        } else {
            menu.addItem(note("Nothing is waiting"))
        }
        menu.addItem(.separator())

        let critters = menu.addItem(withTitle: "Critter", action: nil, keyEquivalent: "")
        critters.submenu = NSMenu()
        add(Design.all, to: critters.submenu!)
        critters.submenu!.addItem(.separator())
        add(Design.own, to: critters.submenu!)
        add("Create Your Own…", #selector(showStudio), to: critters.submenu!)
        add("Animate While Waiting", #selector(toggleActing), to: menu).state = store.actsWhileWaiting ? .on : .off
        if store.critter.pace < 1 { add("Crawl Slowly", #selector(toggleDawdling), to: menu).state = store.letsThemDawdle ? .on : .off }
        let keys = menu.addItem(withTitle: "Shortcut", action: nil, keyEquivalent: "")
        keys.submenu = NSMenu()
        for choice in Shortcut.Choice.allCases {
            let entry = add(choice.title, #selector(chooseShortcut(_:)), to: keys.submenu!)
            entry.representedObject = choice.rawValue
            entry.state = choice == shortcut.choice ? .on : .off
        }
        if !shortcut.isWorking { menu.addItem(note("\(shortcut.choice.title) is taken by another app")) }
        add("Open at Login", #selector(toggleLogin), to: menu).state = LoginItem.isOn ? .on : .off
        if notificationsDenied { add("Turn On Notifications…", #selector(openNotificationSettings), to: menu) }
        menu.addItem(.separator())
        add("About Critter", #selector(showAbout), to: menu)
        menu.addItem(withTitle: "Quit Critter", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func open() { openNext() }
    @objc private func showStudio() { openStudio() }
    @objc private func toggleActing() { animate(!store.actsWhileWaiting) }
    @objc private func toggleDawdling() { dawdle(!store.letsThemDawdle) }
    @objc private func toggleLogin() { LoginItem.toggle() }

    @objc private func chooseShortcut(_ sender: NSMenuItem) {
        if let choice = (sender.representedObject as? String).flatMap(Shortcut.Choice.init) { shortcut.choice = choice }
    }

    @objc private func chooseCritter(_ sender: NSMenuItem) {
        choose(Design.named(sender.representedObject as? String))
    }

    @objc private func openNotificationSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)")!)
    }

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    private func add(_ designs: [Design], to menu: NSMenu) {
        for design in designs {
            let entry = add(design.name, #selector(chooseCritter(_:)), to: menu)
            entry.representedObject = design.id
            entry.image = MainActor.assumeIsolated { Self.picture(design, .standing) }
            entry.state = design.id == store.critter.id ? .on : .off
        }
    }

    private func note(_ text: String) -> NSMenuItem { NSMenuItem(title: text, action: nil, keyEquivalent: "") }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        entry.target = self
        return entry
    }

    /// Half its usual size, so each of its cells still lands on whole pixels of a Retina screen.
    @MainActor private static func picture(_ design: Design, _ pose: CritterView.Pose) -> NSImage? {
        let renderer = ImageRenderer(content: CritterView(design: design, pose: pose))
        renderer.scale = 1
        guard let drawn = renderer.cgImage else { return nil }
        return NSImage(cgImage: drawn, size: NSSize(width: CritterView.size.width / 2, height: CritterView.size.height / 2))
    }
}
