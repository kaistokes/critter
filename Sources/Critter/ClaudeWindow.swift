import AppKit

enum ClaudeWindow {
    static let bundleID = "com.anthropic.claudefordesktop"
    /// Smaller than any window you'd read a chat in, so Claude's pop-ups are skipped.
    private static let smallest = CGSize(width: 480, height: 320)

    /// Claude floats its window while a chat controls the computer.
    private static let layers = [NSWindow.Level.normal.rawValue, NSWindow.Level.floating.rawValue]

    static var isInFront: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleID }

    /// Claude's frontmost window on this desktop, in screen coordinates. Reading only its position needs no permission.
    static func frame() -> NSRect? {
        let pids = Set(NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).map(\.processIdentifier))
        guard !pids.isEmpty, let primary = NSScreen.screens.first,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]]
        else { return nil }
        for window in windows {
            guard let pid = window[kCGWindowOwnerPID] as? pid_t, pids.contains(pid),
                  layers.contains(window[kCGWindowLayer] as? Int ?? -1), (window[kCGWindowAlpha] as? Double ?? 0) > 0,
                  let bounds = window[kCGWindowBounds] as? NSDictionary, let r = CGRect(dictionaryRepresentation: bounds),
                  r.width >= smallest.width, r.height >= smallest.height
            else { continue }
            // Window lists measure down from the top of the primary screen; AppKit measures up from its bottom.
            return NSRect(x: r.minX, y: primary.frame.height - r.maxY, width: r.width, height: r.height)
        }
        return nil
    }
}
