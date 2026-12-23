import AppKit
@testable import Critter
import Testing

@MainActor @Suite struct MenuTests {
    @Test func choosingACritterTicksIt() throws {
        _ = NSApplication.shared
        let store = ChatStore()
        let item = MenuBarItem(store: store, shortcut: Shortcut(defaults: nil) {}, next: { nil }, openNext: {},
                               choose: { store.critter = $0 })
        let menu = NSMenu()
        func critters() throws -> NSMenu {
            item.menuNeedsUpdate(menu)
            return try #require(menu.item(withTitle: "Critter")?.submenu)
        }

        #expect(try critters().items.filter { $0.image != nil }.map(\.title) == Design.all.map(\.name))
        #expect(try critters().items.last?.title == "Create Your Own…")
        #expect(try critters().items.filter { $0.state == .on }.map(\.title) == ["Claude Critter"])
        try critters().performActionForItem(at: Design.all.firstIndex { $0.id == "frog" }!)
        #expect(try critters().items.filter { $0.state == .on }.map(\.title) == ["Frog"])
    }

    @Test func onlyASlowCritterOffersToHurry() {
        _ = NSApplication.shared
        let store = ChatStore()
        let item = MenuBarItem(store: store, shortcut: Shortcut(defaults: nil) {}, next: { nil }, openNext: {}, choose: { _ in },
                               animate: { store.actsWhileWaiting = $0 }, dawdle: { store.letsThemDawdle = $0 })
        let menu = NSMenu()
        item.menuNeedsUpdate(menu)
        #expect(menu.item(withTitle: "Crawl Slowly") == nil)
        #expect(store.pace == 1)
        menu.performActionForItem(at: menu.indexOfItem(withTitle: "Animate While Waiting"))
        #expect(!store.actsWhileWaiting)

        store.critter = .named("snail")
        item.menuNeedsUpdate(menu)
        #expect(menu.item(withTitle: "Animate While Waiting")?.state == .off)
        #expect(menu.item(withTitle: "Crawl Slowly")?.state == .on)
        #expect(store.pace < 1)
        menu.performActionForItem(at: menu.indexOfItem(withTitle: "Crawl Slowly"))
        #expect(store.pace == 1)
    }
}
