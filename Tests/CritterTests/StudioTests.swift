import Foundation
@testable import Critter
import Testing

@MainActor @Suite struct StudioTests {
    private let folder = StudioFolder(root: FileManager.default.temporaryDirectory.appendingPathComponent("studio-\(UUID())"))

    private func fields(_ change: (inout [String: Any]) -> Void = { _ in }) -> [String: Any] {
        var fields = Design.frog.fields
        change(&fields)
        return fields
    }

    private func draft(_ name: String, _ fields: [String: Any]) throws {
        try JSONSerialization.data(withJSONObject: fields).write(to: folder.root.appendingPathComponent("drafts/\(name).json"))
    }

    @Test(arguments: Design.all.map(\.id)) func everyCritterSurvivesAFile(_ id: String) throws {
        let design = Design.named(id)
        let read = try DesignFile(JSONSerialization.data(withJSONObject: design.fields), id: id).design
        #expect(NSDictionary(dictionary: read.fields).isEqual(to: design.fields))
    }

    @Test func mistakesAreExplained() throws {
        func problem(_ change: (inout [String: Any]) -> Void) -> String {
            do {
                _ = try DesignFile(JSONSerialization.data(withJSONObject: fields(change)), id: "x")
                return "none"
            } catch { return error.localizedDescription }
        }
        #expect(problem { _ in } == "none")
        #expect(problem { $0["body"] = [String(repeating: "G", count: 21)] }.contains("21 cells wide"))
        #expect(problem { $0["body"] = [String](repeating: "G", count: 17) }.contains("The most is 17"))
        #expect(problem { $0["asleep"] = ["G?"] }.contains("“?”"))
        #expect(problem { $0["asleep"] = ["..."] }.contains("empty"))
        #expect(problem { $0["legs"] = [["G"]] }.contains("three lists"))
        #expect(problem { $0["accent"] = "?" }.contains("accent"))
        #expect(problem { $0["paints"] = ["G": "green"] }.contains("#8A5A3C"))
        #expect(problem { $0["act"] = [["hold": 0, "rows": ["G"]]] }.contains("beat 1"))
        #expect(problem { $0["pace"] = 0 }.contains("pace"))
        #expect(problem { $0["name"] = " " }.contains("name"))
        #expect(throws: DesignFile.Problem.self) { try DesignFile(Data("{".utf8), id: "x") }
    }

    @Test func theGuidesExampleIsRight() throws {
        let example = try #require(StudioGuide.text.components(separatedBy: "```json").last?.components(separatedBy: "```").first)
        #expect(try DesignFile(Data(example.utf8), id: "x").design.name == "Otter")
    }

    @Test func keepingAVersionReplacesTheOneBefore() throws {
        try folder.prepare()
        try draft("tree-frog-a", fields { $0["name"] = "First" })
        try draft("tree-frog-b", fields { $0["name"] = "Second" })
        try draft("broken", ["name": "Broken"])
        #expect(folder.entries().filter { $0.design != nil }.count == 2)
        for entry in folder.entries() where entry.design != nil { #expect(try folder.keep(entry).id == "own-tree-frog") }
        #expect(folder.ownDesigns().map(\.name) == ["Second"])
    }

    @Test func claudeHearsEachMessageOnce() throws {
        try folder.prepare()
        #expect(folder.claude() == .away)
        try folder.add(.init(from: .you, text: "An otter, 50% bigger\nwith a “shell”"))
        #expect(folder.unheard().map(\.text) == ["An otter, 50% bigger\nwith a “shell”"])
        try folder.markHeard(upTo: folder.messages().count)
        #expect(folder.unheard().isEmpty)
        #expect(folder.claude() == .working)
        #expect(StudioTool.run(["reply", "Here are three."], in: folder) == 0)
        #expect(folder.unheard().isEmpty)
        #expect(folder.claude(now: Date().addingTimeInterval(120)) == .away)
        try folder.startListening()
        #expect(folder.claude() == .listening)
    }

    @Test func sendingOpensClaudeOnceAndOnlyWhenItIsAway() throws {
        var links: [URL] = []
        let studio = Studio(folder: folder, use: { _ in }, ownChanged: {}, openLink: { links.append($0); return true })
        studio.start()
        defer { studio.stop() }
        studio.words = "Cats + dogs & 100% fluff"
        studio.send()
        studio.words = "And a hat"
        studio.send()
        #expect(links.count == 1)
        let link = try #require(links.first), query = URLComponents(url: link, resolvingAgainstBaseURL: false)?.queryItems
        #expect(query?.first { $0.name == "q" }?.value?.contains("Cats + dogs & 100% fluff") == true)
        #expect(link.absoluteString.contains("%2B"))
        #expect(query?.first { $0.name == "folder" }?.value == folder.root.path)
        #expect(folder.unheard().count == 2)
    }

    @Test func usingADraftKeepsItAndTellsClaude() throws {
        var used: [String] = []
        let studio = Studio(folder: folder, use: { used.append($0.id) }, ownChanged: {}, openLink: { _ in true })
        studio.start()
        defer { studio.stop() }
        try draft("otter-a", fields())
        studio.refresh()
        #expect(studio.picked == "drafts/otter-a.json")
        studio.useCritter()
        #expect(used == ["own-otter"])
        #expect(folder.ownDesigns().map(\.id) == ["own-otter"])
        #expect(folder.unheard().last?.text.contains("Use This Critter") == true)
    }
}
