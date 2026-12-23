import Foundation
@testable import Critter
import Testing

@Suite struct ShortcutTests {
    @Test func remembersYourChoice() throws {
        let name = "critter-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        #expect(Shortcut.saved(in: defaults) == .optionTab)
        let shortcut = Shortcut(defaults: defaults) {}
        shortcut.choice = .off
        #expect(shortcut.isWorking)
        #expect(Shortcut.saved(in: defaults) == .off)
    }

    @Test func aChoiceFromAnotherVersionFallsBack() throws {
        let name = "critter-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("hyperP", forKey: "shortcut")
        #expect(Shortcut.saved(in: defaults) == .optionTab)
    }
}
