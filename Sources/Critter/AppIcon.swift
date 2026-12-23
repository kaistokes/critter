import AppKit
import SwiftUI

/// The frog, peeping over the bottom edge. The build script turns this into the app's icon.
@MainActor enum AppIcon {
    static func write(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                let renderer = ImageRenderer(content: Picture())
                renderer.scale = CGFloat(points * factor) / Picture.side
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                try png.write(to: folder.appendingPathComponent("icon_\(points)x\(points)\(factor == 2 ? "@2x" : "").png"))
            }
        }
    }

    /// Everyone, seven to a row, for the README.
    static func writeLineup(to file: URL) throws {
        let rows = stride(from: 0, to: Design.all.count, by: 7).map { Array(Design.all[$0..<min($0 + 7, Design.all.count)]) }
        let everyone = VStack(spacing: 14) {
            ForEach(rows, id: \.first?.id) { row in
                HStack(spacing: 14) { ForEach(row) { CritterView(design: $0, pose: .waiting) } }
            }
        }
        let renderer = ImageRenderer(content: everyone)
        renderer.scale = 4
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: file)
    }

    private struct Picture: View {
        static let side: CGFloat = 1024
        /// Apple's icon grid: the plate, its corners, and the margin for a shadow.
        private static let plate: CGFloat = 824

        var body: some View {
            Color(hex: 0xF7B7C6)
                .overlay(alignment: .top) { CritterView(design: .frog).scaleEffect(21, anchor: .top).offset(x: 10, y: 300) }
                .frame(width: Self.plate, height: Self.plate)
                .clipShape(RoundedRectangle(cornerRadius: 185, style: .continuous))
                .frame(width: Self.side, height: Self.side)
        }
    }
}
