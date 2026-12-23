import Foundation
import CritterCore
import UserNotifications

final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private let center: UNUserNotificationCenter
    private let onDenied: (Bool) -> Void
    private let onOpen: (Destination) -> Void

    /// Create this before the app finishes launching, or the click that launched it is lost.
    /// Nil outside an app bundle, where the notification centre crashes.
    init?(onDenied: @escaping (Bool) -> Void, onOpen: @escaping (Destination) -> Void) {
        guard Bundle.main.bundleIdentifier != nil else { return nil }
        center = .current()
        self.onDenied = onDenied
        self.onOpen = onOpen
        super.init()
        center.delegate = self
    }

    func askPermission() {
        center.requestAuthorization(options: [.alert]) { [weak self] _, _ in self?.checkPermission() }
    }

    func checkPermission() {
        center.getNotificationSettings { [weak self] settings in
            let denied = settings.authorizationStatus == .denied
            DispatchQueue.main.async { self?.onDenied(denied) }
        }
    }

    func publish(_ edition: NewsDesk.Edition) {
        for chat in edition.announce {
            let content = UNMutableNotificationContent()
            content.title = chat.title
            content.body = NewsDesk.body(for: chat)
            content.userInfo = Destination(chat)?.userInfo ?? [:]
            center.add(UNNotificationRequest(identifier: chat.threadID, content: content, trigger: nil))
        }
        center.getDeliveredNotifications { [center] delivered in
            let stale = delivered.map(\.request.identifier).filter { !edition.wanted.contains($0) }
            if !stale.isEmpty { center.removeDeliveredNotifications(withIdentifiers: stale) }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        let destination = Destination(userInfo: response.notification.request.content.userInfo)
        let clicked = response.actionIdentifier == UNNotificationDefaultActionIdentifier
        DispatchQueue.main.async {
            if clicked, let destination { self.onOpen(destination) }
            done()
        }
    }
}
