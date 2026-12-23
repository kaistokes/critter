import Foundation

/// A critter somebody made, as a file. People and Claude write these by hand, so every mistake gets a plain explanation.
struct DesignFile {
    struct Problem: LocalizedError, Equatable {
        let errorDescription: String?
        init(_ text: String) { errorDescription = text }
    }

    let design: Design
    /// What's different about this version, in a few words.
    let note: String

    init(_ data: Data, id: String) throws {
        guard data.count < 1_000_000 else { throw Problem("The file is over 1 MB.") }
        let read: Any
        do { read = try JSONSerialization.jsonObject(with: data) } catch {
            throw Problem("It isn't valid JSON: \((error as NSError).userInfo[NSDebugDescriptionErrorKey] ?? error.localizedDescription)")
        }
        guard let file = read as? [String: Any] else { throw Problem("The file must hold one JSON object.") }

        func rows(_ value: Any?, _ name: String) throws -> [String] {
            guard let rows = value as? [String], !rows.isEmpty else { throw Problem("“\(name)” must be a list of rows of letters.") }
            return rows
        }
        func number(_ value: Any?, _ name: String, _ range: ClosedRange<Double>) throws -> Double {
            guard let number = value as? Double, range.contains(number) else {
                throw Problem("“\(name)” must be a number from \(range.lowerBound) to \(range.upperBound).")
            }
            return number
        }

        guard let name = (file["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), (1...30).contains(name.count) else {
            throw Problem("“name” must be 1 to 30 letters long.")
        }
        guard let colours = file["paints"] as? [String: String] else { throw Problem("“paints” must give each letter a colour, such as {\"B\": \"#8A5A3C\"}.") }
        var paints: [Character: Int] = [:]
        for (letter, colour) in colours {
            guard letter.count == 1, letter != "." else { throw Problem("“\(letter)” in “paints” must be a single character, and not a dot.") }
            let digits = colour.dropFirst()
            guard colour.first == "#", digits.count == 6, digits.allSatisfy(\.isHexDigit), let hex = Int(digits, radix: 16) else {
                throw Problem("“\(colour)” in “paints” must look like #8A5A3C.")
            }
            paints[Character(letter)] = hex
        }
        guard let accent = (file["accent"] as? String)?.first, paints[accent] != nil else { throw Problem("“accent” must be one of the letters in “paints”.") }
        guard let legs = file["legs"] as? [[String]], legs.count == 3 else {
            throw Problem("“legs” must be three lists of rows: standing, then the two halves of a step.")
        }
        let beats = try (file["act"] as? [[String: Any]] ?? []).enumerated().map { index, beat in
            Design.Beat(hold: try number(beat["hold"], "hold” in beat \(index + 1) of “act", 0.05...10),
                        body: try rows(beat["rows"], "rows” in beat \(index + 1) of “act"))
        }
        guard file["act"] == nil || !beats.isEmpty else { throw Problem("“act” must be a list of beats, each with “hold” and “rows”.") }
        guard beats.count <= 200 else { throw Problem("“act” has more than 200 beats.") }

        design = Design(
            id: id, name: name, paints: paints, accent: accent, leans: file["leans"] as? Bool ?? false,
            pace: try file["pace"].map { try number($0, "pace", 0.1...2) } ?? 1,
            body: try rows(file["body"], "body"), waiting: try rows(file["waiting"], "waiting"), act: beats,
            asleep: try rows(file["asleep"], "asleep"), legs: legs)
        note = file["note"] as? String ?? ""
        try design.check()
    }
}

extension Design {
    /// Every picture it can show, with a name for each.
    var pictures: [(name: String, rows: [String])] {
        [("standing", rows(.standing)), ("step 1", rows(.stepping(0))), ("step 2", rows(.stepping(1))),
         ("waiting", rows(.waiting)), ("asleep", rows(.asleep))]
            + act.enumerated().map { ("act \($0 + 1)", $1.body + legs[0]) }
    }

    func check() throws {
        for (name, rows) in pictures {
            guard rows.count <= Self.height else {
                throw DesignFile.Problem("“\(name)” is \(rows.count) rows tall with its legs. The most is \(Self.height).")
            }
            for (index, row) in rows.enumerated() {
                guard row.count <= Self.width else {
                    throw DesignFile.Problem("Row \(index + 1) of “\(name)” is \(row.count) cells wide. The most is \(Self.width).")
                }
                if let stray = row.first(where: { $0 != "." && paints[$0] == nil }) {
                    throw DesignFile.Problem("Row \(index + 1) of “\(name)” uses “\(stray)”, which isn't in “paints”.")
                }
            }
            guard rows.joined().contains(where: { $0 != "." }) else { throw DesignFile.Problem("“\(name)” is empty.") }
        }
    }

    /// The same shape `DesignFile` reads.
    var fields: [String: Any] {
        [
            "id": id, "name": name, "accent": String(accent), "leans": leans, "pace": pace,
            "paints": Dictionary(uniqueKeysWithValues: paints.map { (String($0), String(format: "#%06X", $1)) }),
            "act": act.map { ["hold": $0.hold, "rows": $0.body] },
            "body": body, "waiting": waiting, "asleep": asleep, "legs": legs,
        ]
    }
}
