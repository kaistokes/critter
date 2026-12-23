import Combine
import CritterCore

/// What the notes show and do. Main thread only.
final class ChatStore: ObservableObject {
    var critter = Design.standard
    /// Off, it holds still while a chat waits.
    var actsWhileWaiting = true
    /// Off, everyone walks at the same speed.
    var letsThemDawdle = true
    var pace: Double { letsThemDawdle ? critter.pace : 1 }
    @Published var activities: [String: Activity] = [:]
    /// The note a `Stage` script is pointing at, since its pointer isn't the real one.
    @Published var pointedAt: String?

    var open: (Chat) -> Void = { _ in }
    var dismiss: (Chat) -> Void = { _ in }
    var markRead: (Chat) -> Void = { _ in }
}
