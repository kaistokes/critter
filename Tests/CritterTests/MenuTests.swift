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

        #expect(try critters().items.count == Design.all.count)
        #expect(try critters().items.allSatisfy { $0.image != nil })
        #expect(try critters().items.filter { $0.state == .on }.map(\.title) == ["Claude Critter"])
        try critters().performActionForItem(at: Design.all.firstIndex { $0.id == "frog" }!)
        #expect(try critters().items.filter { $0.state == .on }.map(\.title) == ["Frog"])
    }
}
