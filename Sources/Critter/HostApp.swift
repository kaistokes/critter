import AppKit
import Darwin

/// Finds the app a chat runs inside, such as the terminal it was started from.
enum HostApp {
    static func app(running pid: pid_t) -> NSRunningApplication? {
        let me = getpid()
        return NSWorkspace.shared.runningApplications.first {
            $0.activationPolicy == .regular && $0.processIdentifier != me
                && isDescendant(pid, of: $0.processIdentifier)
        }
    }

    static func isDescendant(_ pid: pid_t, of ancestor: pid_t) -> Bool {
        var current = pid
        for _ in 0..<64 {
            if current == ancestor { return true }
            if current <= 1 { return false }
            var info = kinfo_proc()
            var size = MemoryLayout<kinfo_proc>.size
            var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, current]
            guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return false }
            current = info.kp_eproc.e_ppid
        }
        return false
    }
}
