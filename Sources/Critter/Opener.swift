import AppKit
import CritterCore

/// Where a click should lead. Small enough to travel inside a notification.
enum Destination: Equatable {
    case link(URL)
    case process(Int32)

    init?(_ chat: Chat) {
        if let link = chat.link {
            self = .link(link)
        } else if let pid = chat.pid {
            self = .process(pid)
        } else {
            return nil
        }
    }

    var userInfo: [String: Any] {
        switch self {
        case .link(let url): ["link": url.absoluteString]
        case .process(let pid): ["pid": Int(pid)]
        }
    }

    init?(userInfo: [AnyHashable: Any]) {
        if let url = (userInfo["link"] as? String).flatMap(URL.init(string:)) {
            self = .link(url)
        } else if let pid = userInfo["pid"] as? Int {
            self = .process(Int32(pid))
        } else {
            return nil
        }
    }

    func open() {
        switch self {
        case .link(let url): NSWorkspace.shared.open(url)
        case .process(let pid):
            guard let app = HostApp.app(running: pid) else { return }
            NSApp.yieldActivation(to: app)
            app.activate()
        }
    }
}
