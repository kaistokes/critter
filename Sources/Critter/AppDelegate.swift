import AppKit
import CritterCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let critterKey = "critter"
    private static let actKey = "actsWhileWaiting"
    private static let dawdleKey = "crawlsSlowly"

    private let isDemo: Bool
    private let defaults: UserDefaults?
    private let store = ChatStore()
    private var poller: Poller!
    private var menuBar: MenuBarItem!
    private var lookout: Lookout!
    private var shortcut: Shortcut!
    private var notifier: Notifier?
    private var studio: StudioWindow!
    private var stayAwake: NSObjectProtocol?
    private var quitSignal: DispatchSourceSignal?

    init(isDemo: Bool) {
        self.isDemo = isDemo
        defaults = isDemo ? nil : .standard
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        if !isDemo {
            notifier = Notifier(onDenied: { [weak self] in self?.menuBar.notificationsDenied = $0 }, onOpen: { $0.open() })
        }
        poller = Poller(source: isDemo ? Demo() : Reader(), ledger: Ledger(defaults: defaults),
                        onReport: { [weak self] in self?.show($0) },
                        onNews: { [weak self] in self?.publish($0) })
        Design.own = StudioFolder.standard.ownDesigns()
        store.critter = Design.named(defaults?.string(forKey: Self.critterKey))
        store.actsWhileWaiting = defaults?.object(forKey: Self.actKey) as? Bool ?? true
        store.letsThemDawdle = defaults?.object(forKey: Self.dawdleKey) as? Bool ?? true
        lookout = Lookout(store: store, defaults: defaults)
        shortcut = Shortcut(defaults: defaults) { [weak self] in self?.openNext() }
        menuBar = MenuBarItem(store: store, shortcut: shortcut, next: { [lookout] in lookout?.next },
                              openNext: { [weak self] in self?.openNext() }, choose: { [weak self] in self?.choose($0) },
                              animate: { [weak self] in self?.animate($0) }, dawdle: { [weak self] in self?.dawdle($0) },
                              openStudio: { [weak self] in MainActor.assumeIsolated { self?.studio.show() } })
        studio = MainActor.assumeIsolated {
            StudioWindow(studio: Studio(use: { [weak self] in self?.choose($0) }, ownChanged: { [weak self] in self?.reloadOwn() }))
        }
        store.open = { [weak self] in self?.open($0) }
        store.dismiss = { [poller] in poller?.dismiss($0.threadID) }
        store.markRead = { [lookout] in lookout?.markRead($0) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // App Nap would stretch the timer to minutes, and notifications with it.
        stayAwake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                          reason: "Watching for chats that need you")
        watchClaude()
        quitOnTerminate()
        notifier?.askPermission()
        if defaults?.bool(forKey: "hasSaidHello") != true {
            defaults?.set(true, forKey: "hasSaidHello")
            lookout.sayHello()
        }
    }

    /// Opening Critter while it runs shows you where it is.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        lookout.sayHello()
        notifier?.checkPermission()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) { poller.saveNow() }

    /// The new one steps out, so you can see who you picked.
    private func choose(_ design: Design) {
        store.critter = design
        defaults?.set(design.id, forKey: Self.critterKey)
        menuBar.critterChanged(waiting: lookout.waiting)
        lookout.sayHello()
    }

    private func reloadOwn() {
        Design.own = StudioFolder.standard.ownDesigns()
        // Its critter may have gone in the Trash.
        if Design.named(store.critter.id).id != store.critter.id { choose(.standard) }
    }

    private func animate(_ acts: Bool) {
        store.actsWhileWaiting = acts
        defaults?.set(acts, forKey: Self.actKey)
        lookout.sayHello()
    }

    /// Steps out at the new speed.
    private func dawdle(_ slow: Bool) {
        store.letsThemDawdle = slow
        defaults?.set(slow, forKey: Self.dawdleKey)
        lookout.sayHello()
    }

    private func openNext() {
        if let chat = lookout.next { open(chat) }
    }

    private func show(_ report: Poller.Report) {
        store.activities = report.activities
        lookout.show(report.snapshot)
        menuBar.canReadChats = report.snapshot.readable
        menuBar.show(waiting: lookout.waiting)
    }

    private func publish(_ edition: NewsDesk.Edition) {
        var edition = edition
        if lookout.announce(edition.announce) { edition.announce = [] }
        notifier?.publish(edition)
        guard isDemo else { return }
        for chat in edition.announce { say("Would notify: \(chat.title) / \(NewsDesk.body(for: chat))") }
    }

    private func open(_ chat: Chat) {
        guard let destination = Destination(chat) else { return }
        lookout.opened(chat)
        menuBar.show(waiting: lookout.waiting)
        // A demo link names a chat that doesn't exist, so Claude must never be sent it.
        if isDemo { say("Would open: \(destination)") } else { destination.open() }
    }

    private func say(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }

    private func watchClaude() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                self?.setClaudeInFront(app?.bundleIdentifier == ClaudeWindow.bundleID)
            }
        poller.start(claudeInFront: ClaudeWindow.isInFront && !isDemo)
        lookout.claudeInFront = ClaudeWindow.isInFront
    }

    private func setClaudeInFront(_ value: Bool) {
        // Claude's chat on screen is never one of the demo's.
        if !isDemo { poller.setClaudeInFront(value) }
        lookout.claudeInFront = value
        menuBar.show(waiting: lookout.waiting)
        notifier?.checkPermission()
    }

    /// Lets the installer's `pkill` save on the way out like Quit does.
    private func quitOnTerminate() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        quitSignal = source
    }
}
