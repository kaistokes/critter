import ServiceManagement

/// Whether macOS opens Critter when you log in. macOS keeps the setting, so it can also change in System Settings.
enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    /// True when it is off because someone turned it off in System Settings, where it has to be turned back on.
    static var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    static func toggle() {
        do {
            if isOn { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch {
            NSLog("Critter couldn't change its login item: \(error.localizedDescription)")
        }
        if needsApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}
