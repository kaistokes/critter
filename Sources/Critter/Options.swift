import Foundation

/// What to run. Unknown arguments are ignored because macOS adds its own.
enum Mode: Equatable {
    case live
    /// Invented chats, no notifications, and only the studio saves anything or opens Claude.
    case demo
    /// Prints every critter's artwork as JSON, for the test page in `bench`.
    case designs
    /// Prints your chats and their states.
    case dump
    /// Claude's side of the studio.
    case studio([String])
    /// Writes the app icon's iconset to a folder.
    case icon(URL)
    /// Draws the README's GIF.
    case film(URL)
    /// Writes a picture of every critter for the README.
    case lineup(URL)

    init(_ arguments: [String]) {
        if arguments.count > 1, arguments[1] == "--studio" {
            self = .studio(Array(arguments.dropFirst(2)))
        } else if let flag = arguments.firstIndex(of: "--icon"), arguments.indices.contains(flag + 1) {
            self = .icon(URL(fileURLWithPath: arguments[flag + 1]))
        } else if let flag = arguments.firstIndex(of: "--lineup"), arguments.indices.contains(flag + 1) {
            self = .lineup(URL(fileURLWithPath: arguments[flag + 1]))
        } else if let flag = arguments.firstIndex(of: "--film"), arguments.indices.contains(flag + 1) {
            self = .film(URL(fileURLWithPath: arguments[flag + 1]))
        } else if arguments.contains("--designs") {
            self = .designs
        } else if arguments.contains("--dump") {
            self = .dump
        } else {
            self = arguments.contains("--demo") ? .demo : .live
        }
    }
}
