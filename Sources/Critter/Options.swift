import Foundation

/// What to run. Unknown arguments are ignored because macOS adds its own.
enum Mode: Equatable {
    case live
    /// Invented chats, nothing saved, no notifications, and Claude is never opened.
    case demo
    /// The scripted scene in the README.
    case showcase
    /// Prints every critter's artwork as JSON, for the test page in `bench`.
    case designs
    /// Prints your chats and their states.
    case dump
    /// Writes the app icon's iconset to a folder.
    case icon(URL)
    /// Writes a picture of every critter for the README.
    case lineup(URL)

    init(_ arguments: [String]) {
        if let flag = arguments.firstIndex(of: "--icon"), arguments.indices.contains(flag + 1) {
            self = .icon(URL(fileURLWithPath: arguments[flag + 1]))
        } else if let flag = arguments.firstIndex(of: "--lineup"), arguments.indices.contains(flag + 1) {
            self = .lineup(URL(fileURLWithPath: arguments[flag + 1]))
        } else if arguments.contains("--designs") {
            self = .designs
        } else if arguments.contains("--dump") {
            self = .dump
        } else if arguments.contains("--showcase") {
            self = .showcase
        } else {
            self = arguments.contains("--demo") ? .demo : .live
        }
    }
}
