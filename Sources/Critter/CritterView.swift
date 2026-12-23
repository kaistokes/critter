import SwiftUI

/// Whoever you picked, in one pose.
struct CritterView: View {
    enum Pose: Equatable { case standing, waiting, stepping(Int), asleep
        /// This long into its act.
        case acting(TimeInterval)
    }

    static let cell: CGFloat = 2
    static let size = CGSize(width: CGFloat(Design.width) * cell, height: CGFloat(Design.height) * cell)

    let design: Design
    var pose = Pose.standing
    /// Cells it settles as it breathes out.
    var sink = 0
    var scale: CGFloat = 1

    var body: some View { RowsView(rows: design.rows(pose), paints: design.paints, cell: Self.cell * scale, sink: sink) }
}

/// Rows of letters as coloured cells, standing on the bottom.
struct RowsView: View {
    let rows: [String]
    let paints: [Character: Int]
    let cell: CGFloat
    var sink = 0

    var body: some View {
        Canvas { context, _ in
            let top = Design.height - rows.count + sink
            for (y, row) in rows.enumerated() {
                for (x, mark) in row.enumerated() {
                    guard let paint = paints[mark] else { continue }
                    let square = CGRect(x: CGFloat(x) * cell, y: CGFloat(y + top) * cell, width: cell, height: cell)
                    context.fill(Path(square), with: .color(Color(hex: paint)), style: FillStyle(antialiased: false))
                }
            }
        }
        .frame(width: CGFloat(Design.width) * cell, height: CGFloat(Design.height) * cell)
    }
}

extension Design {
    func rows(_ pose: CritterView.Pose) -> [String] {
        switch pose {
        case .standing: body + legs[0]
        case .waiting: waiting + legs[0]
        case .acting(let time): beat(at: time) + legs[0]
        case .stepping(let half): body + legs[1 + half % 2]
        case .asleep: asleep
        }
    }

    private func beat(at time: TimeInterval) -> [String] {
        guard !act.isEmpty else { return waiting }
        var left = time.truncatingRemainder(dividingBy: act.reduce(0) { $0 + $1.hold })
        for beat in act {
            if left < beat.hold { return beat.body }
            left -= beat.hold
        }
        return waiting
    }
}

/// The critter with nothing to do: it settles down, shuts its eyes and snores.
struct DozingCritter: View {
    private static let asleep: TimeInterval = 0.6
    private static let breath: TimeInterval = 2.4
    private static let z = ["XXXX", "..X.", ".X..", "XXXX"]
    private static let snore = CGSize(width: 24, height: 38)

    let design: Design
    /// Seconds since it had nothing to do.
    let age: TimeInterval
    /// Whether it will be mirrored, so its snores can be drawn to read the right way round.
    var isMirrored = false

    var body: some View {
        CritterView(design: design, pose: age < Self.asleep ? .standing : .asleep, sink: isBreathingOut ? 1 : 0)
            .overlay(alignment: .topLeading) { snores.offset(x: -14, y: -22) }
    }

    private var isBreathingOut: Bool {
        age >= Self.asleep && (age - Self.asleep).truncatingRemainder(dividingBy: Self.breath) < Self.breath / 2
    }

    /// Two at a time, each growing as it drifts up and away from the edge.
    private var snores: some View {
        Canvas { context, size in
            for start in [0, Self.breath / 2] {
                let time = age - Self.asleep - start
                guard time >= 0 else { continue }
                let rise = time.truncatingRemainder(dividingBy: Self.breath) / Self.breath
                let cell: CGFloat = rise < 0.3 ? 1.5 : rise < 0.65 ? 2 : 2.5
                let left = size.width - 10 - (rise * 12).rounded()
                let top = ((1 - rise) * (size.height - 10)).rounded()
                var letter = Path()
                for (y, row) in Self.z.enumerated() {
                    for (x, mark) in row.enumerated() where mark == "X" {
                        letter.addRect(CGRect(x: left + CGFloat(isMirrored ? row.count - 1 - x : x) * cell, y: top + CGFloat(y) * cell, width: cell, height: cell))
                    }
                }
                context.fill(letter, with: .color(design.colour.opacity(rise > 0.75 ? (1 - rise) * 4 : 1)))
            }
        }
        .frame(width: Self.snore.width, height: Self.snore.height)
    }
}
