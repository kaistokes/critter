import AppKit
import CritterCore

let mode = Mode(CommandLine.arguments)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
var delegate: NSApplicationDelegate?

switch mode {
case .dump:
    let reader = Reader()
    for c in reader.read().chats {
        let doing = c.state == .working ? c.cliSessionID.map { reader.activity(cliSessionID: $0).label } : c.detail
        print("\(c.state)".padding(toLength: 9, withPad: " ", startingAt: 0), "[\(c.home.name)]", c.title, "·", doing ?? "")
    }
    exit(0)
case .icon(let folder):
    try MainActor.assumeIsolated { try AppIcon.write(to: folder) }
    exit(0)
case .lineup(let file):
    try MainActor.assumeIsolated { try AppIcon.writeLineup(to: file) }
    exit(0)
case .designs:
    print(String(decoding: try Design.exportAll(), as: UTF8.self))
    exit(0)
case .studio(let arguments): exit(StudioTool.run(arguments))
case .film(let file):
    try MainActor.assumeIsolated { try Film.write(to: file) }
    exit(0)
case .live, .demo: delegate = AppDelegate(isDemo: mode == .demo)
}

app.delegate = delegate
app.run()
