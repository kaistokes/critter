import AppKit
import Carbon.HIToolbox

/// Opens the next chat from any app. Carbon's hot keys, unlike event monitors, need no permission.
final class Shortcut {
    enum Choice: String, CaseIterable {
        case optionTab, controlOptionSpace, controlOptionP, off

        var title: String {
            switch self {
            case .optionTab: "⌥Tab"
            case .controlOptionSpace: "⌃⌥Space"
            case .controlOptionP: "⌃⌥P"
            case .off: "Off"
            }
        }

        /// For the menu: the key, and what is held with it.
        var menuKey: (key: String, modifiers: NSEvent.ModifierFlags) {
            switch self {
            case .optionTab: ("\t", .option)
            case .controlOptionSpace: (" ", [.control, .option])
            case .controlOptionP: ("p", [.control, .option])
            case .off: ("", [])
            }
        }

        fileprivate var carbon: (key: Int, modifiers: Int)? {
            switch self {
            case .optionTab: (kVK_Tab, optionKey)
            case .controlOptionSpace: (kVK_Space, controlKey | optionKey)
            case .controlOptionP: (kVK_ANSI_P, controlKey | optionKey)
            case .off: nil
            }
        }
    }

    private static let defaultsKey = "shortcut"

    /// False when macOS refused the keys. Another app that listens in its own way can still take them without this knowing.
    private(set) var isWorking = true
    var choice: Choice {
        didSet {
            defaults?.set(choice.rawValue, forKey: Self.defaultsKey)
            register()
        }
    }

    private let defaults: UserDefaults?
    private let action: () -> Void
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(defaults: UserDefaults?, action: @escaping () -> Void) {
        self.defaults = defaults
        self.action = action
        choice = Self.saved(in: defaults)
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            Unmanaged<Shortcut>.fromOpaque(context).takeUnretainedValue().action()
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
        register()
    }

    static func saved(in defaults: UserDefaults?) -> Choice {
        defaults?.string(forKey: defaultsKey).flatMap(Choice.init) ?? .optionTab
    }

    private func register() {
        if let key { UnregisterEventHotKey(key) }
        key = nil
        isWorking = true
        guard let (code, modifiers) = choice.carbon else { return }
        let id = EventHotKeyID(signature: 0x504F_5554, id: 1)
        isWorking = RegisterEventHotKey(UInt32(code), UInt32(modifiers), id, GetApplicationEventTarget(), 0, &key) == noErr
    }

    deinit {
        if let key { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
    }
}
