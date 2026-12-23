@testable import Critter
import Testing

@Suite struct DesignTests {
    static let poses: [CritterView.Pose] = [.standing, .waiting, .stepping(0), .stepping(1), .asleep]

    @Test(arguments: Design.all.map(\.id)) func fitsAndHasEveryPaint(_ id: String) {
        let design = Design.named(id)
        #expect(design.id == id)
        #expect(design.paints[design.accent] != nil)
        #expect(design.legs.count == 3)
        for pose in Self.poses {
            let rows = design.rows(pose)
            #expect(rows.count <= Design.height, "\(pose)")
            #expect(rows.allSatisfy { $0.count <= Design.width }, "\(pose)")
            #expect(Set(rows.joined()).subtracting(design.paints.keys).isSubset(of: ["."]), "\(pose)")
        }
    }

    @Test func idsAreUnique() { #expect(Set(Design.all.map(\.id)).count == Design.all.count) }

    @Test func anUnknownChoiceFallsBack() { #expect(Design.named("dodo").id == Design.standard.id) }
}
