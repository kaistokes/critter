import AppKit
import SwiftUI

/// What Claude runs in the studio's folder, through its `critter` script.
enum StudioTool {
    private static let quiet: TimeInterval = 2

    static func run(_ arguments: [String], in folder: StudioFolder = .standard) -> Int32 {
        do {
            switch (arguments.first, arguments.count) {
            case ("check", 2...): return try check(arguments.dropFirst(), in: folder)
            case ("wait", 1): try wait(in: folder)
            case ("reply", 2):
                try folder.add(.init(from: .claude, text: arguments[1]))
            default:
                say("Use: critter check <file>…   critter wait   critter reply \"<text>\"")
                return 2
            }
            return 0
        } catch {
            say(error.localizedDescription)
            return 1
        }
    }

    /// Says what's wrong with each file, or draws every picture in it to look at.
    private static func check(_ paths: ArraySlice<String>, in folder: StudioFolder) throws -> Int32 {
        var failed = false
        for path in paths {
            let file = URL(fileURLWithPath: path)
            switch StudioFolder.read(file, id: "draft") {
            case .failure(let problem):
                failed = true
                print("\(path): \(problem.localizedDescription)")
            case .success(let made):
                let picture = folder.root.appendingPathComponent("pictures/\(file.deletingPathExtension().lastPathComponent).png")
                try FileManager.default.createDirectory(at: picture.deletingLastPathComponent(), withIntermediateDirectories: true)
                try MainActor.assumeIsolated { try AppIcon.writePNG(DesignSheet(design: made.design), scale: 2, to: picture) }
                let length = made.design.act.reduce(0) { $0 + $1.hold }
                print("\(path): fits. Its act lasts \(String(format: "%.1f", length)) s. Look at pictures/\(picture.lastPathComponent)")
            }
        }
        return failed ? 1 : 0
    }

    private static func wait(in folder: StudioFolder) throws {
        try folder.startListening()
        while folder.isListenerMe {
            let count = folder.messages().count, new = folder.unheard()
            if let last = new.last, Date().timeIntervalSince(last.at) > quiet {
                try folder.markHeard(upTo: count)
                for message in new { print("[\(message.about ?? "new critter")] \(message.text)") }
                return
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        print("Another chat is listening to the studio now, so stop here.")
    }

    private static func say(_ line: String) { FileHandle.standardError.write(Data((line + "\n").utf8)) }
}

/// Every picture of one critter on light and dark, so Claude can see what it drew.
private struct DesignSheet: View {
    private static let across = 7
    let design: Design

    var body: some View {
        VStack(spacing: 0) {
            half(paper: Color(hex: 0xFAF9F5), ink: .black)
            half(paper: Color(hex: 0x262624), ink: .white)
        }
    }

    private func half(paper: Color, ink: Color) -> some View {
        let pictures = design.pictures
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom, spacing: 12) {
                tile("peeking") { peek }
                tile("real size") { CritterView(design: design, pose: .waiting, scale: 0.5) }
                tile("menu bar") { CritterView(design: design, pose: .standing, scale: 0.25) }
            }
            ForEach(Array(stride(from: 0, to: pictures.count, by: Self.across)), id: \.self) { start in
                HStack(spacing: 12) {
                    ForEach(start..<min(start + Self.across, pictures.count), id: \.self) { index in
                        tile(pictures[index].name) { RowsView(rows: pictures[index].rows, paints: design.paints, cell: 4) }
                    }
                }
            }
        }
        .foregroundStyle(ink)
        .padding(12)
        .frame(width: CGFloat(Self.across) * (CritterView.size.width * 2 + 12) + 12, alignment: .leading)
        .background(paper)
    }

    private func tile(_ name: String, @ViewBuilder _ picture: () -> some View) -> some View {
        VStack(spacing: 4) {
            picture()
            Text(name).font(.system(size: 9)).opacity(0.6)
        }
    }

    /// The part that shows at the edge of a window.
    private var peek: some View {
        CritterView(design: design, scale: 2)
            .rotationEffect(design.leans ? -Caller.lean.tilt : .zero, anchor: Caller.middle)
            .offset(y: design.leans ? 2 * Caller.lean.lift : 0)
            .frame(width: 2 * LookoutView.peek, height: 2 * LookoutView.perch.height, alignment: .bottomLeading)
            .clipped()
            .border(.gray.opacity(0.3))
    }
}
