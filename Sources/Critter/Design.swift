import SwiftUI

/// How one critter looks, as rows of letters: each letter is a cell, painted from `paints`, and anything else is clear.
///
/// A design is up to 20 cells wide and 17 tall, stands on the bottom row, and faces left or straight ahead.
/// To add one, write it below and list it in `all`.
struct Design: Identifiable {
    static let width = 20, height = 17

    /// Saved in settings, so it must never change.
    let id: String
    let name: String
    let paints: [Character: Int]
    /// Which paint its snores and its dot for a working chat use.
    let accent: Character
    /// Tips its head round the edge to peek, instead of standing half hidden.
    var leans = false
    let body: [String]
    /// Instead of `body` while a chat is waiting.
    let waiting: [String]
    let asleep: [String]
    /// Standing, then the two halves of a step.
    let legs: [[String]]

    var colour: Color { Color(hex: paints[accent] ?? 0) }

    static let all = [claude, pigeon, frog, cat, ghost, snail, robot]
    static let standard = claude

    static func named(_ id: String?) -> Design { all.first { $0.id == id } ?? standard }
}

extension Design {
    static func exportAll() throws -> Data {
        try JSONSerialization.data(withJSONObject: all.map { design in
            [
                "id": design.id, "name": design.name, "accent": String(design.accent), "leans": design.leans,
                "paints": Dictionary(uniqueKeysWithValues: design.paints.map { (String($0), String(format: "#%06X", $1)) }),
                "body": design.body, "waiting": design.waiting, "asleep": design.asleep, "legs": design.legs,
            ]
        })
    }
}

extension Color {
    init(hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

extension Design {
    /// Throws its arms up.
    static let claude = Design(
        id: "claude", name: "Claude Critter", paints: ["X": 0xD97757, "o": 0x000000], accent: "X", leans: true,
        body: big([".XXXXXXX.", ".XoXXXoX.", "XXXXXXXXX", "XXXXXXXXX", ".XXXXXXX."]),
        waiting: big(["X.......X", "XXXXXXXXX", "XXoXXXoXX", ".XXXXXXX.", ".XXXXXXX.", ".XXXXXXX."]),
        asleep: big([".XXXXXXX.", ".XXXXXXX.", "XXoXXXoXX", "XXXXXXXXX", ".XXXXXXX.", ".X.X.X.X."], shut: "o"),
        legs: [big([".X.X.X.X.", ".X.X.X.X."]), big([".X.X.X.X.", ".X...X..."]), big([".X.X.X.X.", "...X...X."])])

    /// Puffs out its chest.
    static let pigeon = Design(
        id: "pigeon", name: "Pigeon",
        paints: ["H": 0x6F86A8, "E": 0x1B1E2B, "K": 0x38445E, "W": 0x8FA6C6, "B": 0xA9BCD6, "T": 0x55698B,
                 "G": 0x3FAE8C, "V": 0x8E6CC0, "C": 0xC9A7D8, "L": 0xE6D2EE, "F": 0xE8705F], accent: "H",
        body: [
            ".....HHHHH",
            "....HHHHHHH",
            "...HHHLEHHH",
            ".WWHHHEEHHH",
            ".KKHHHHHHHH",
            "....HHHHHHH",
            "...GVGVGVG",
            "...VGVGVGVBB",
            "...CVCVGVBBBBB",
            "..CCCCCCBBWWWWBB",
            "..CCCCCBBWWWWWWWBB",
            "..CCCCCBBWWKWWKWWWTT",
            "...CCCCBBBWWKWWKTTTT",
            "....CCBBBBBBBBBBTT",
            "......BBBBBBBB",
        ],
        waiting: [
            "......HHHHH",
            ".....HHHHHHH",
            "....HHHLEHHH",
            "..WWHHHEEHHH",
            "..KKHHHHHHHH",
            ".....HHHHHHH",
            "..CCVGVGVG",
            ".CCCCVGVGVBB",
            "CLLCCCGVGBBBBB",
            "CLCCCCCVBBWWWWBB",
            "CCCCCCCCBWWWWWWWBB",
            "CCCCCCCCBWWKWWKWWWTT",
            "CCCCCCCCBBWWKWWKTTTT",
            ".CCCCCCBBBBBBBBBTT",
            "..CCCCBBBBBBBB",
        ],
        asleep: [
            ".....HHHHH",
            "....HHHHHHH",
            "...HHHHHHHH",
            ".WWHHHKKHHH",
            ".KKHHHHHHHH",
            "....HHHHHHHBB",
            "...VGVGVGVBBBB",
            "..CCCVCVBBWWWWBB",
            "..CCCCCBBWWWWWWWBB",
            "..CCCCCBBWWKWWKWWWTT",
            "..CCCCCBBBWWKWWKTTTT",
            "...CCCBBBBBBBBBBTT",
        ],
        legs: [[".......F....F", "......FF...FF"], ["......F......F", ".....FF......F"], [".........FF", "........FFF"]])

    /// Blows out its throat.
    static let frog = Design(
        id: "frog", name: "Frog",
        paints: ["G": 0x6DB24A, "D": 0x3F7D33, "E": 0x1D2A1C, "W": 0xF6F7E8, "Y": 0xDDE8A6, "L": 0xF3F8D3, "P": 0xE98F86], accent: "G",
        body: [
            "...GGGG......GGGG",
            "..GWWWWG....GWWWWG",
            "..GEEWWGGGGGGEEWWG",
            "..GEEWWGGGGGGEEWWG",
            ".GGGGGGGGGGGGGGGGGG",
            ".GPPGGGGGGGGGGGGPPG",
            ".GGGDGGGGGGGGGGDGGG",
            "..GGGDDDDDDDDDDGGG",
            "..GGGYYYYYYYYYYGGG",
            ".GGGYYYYYYYYYYYYGGG",
            ".GDGYYYYYYYYYYYYGDG",
            ".GDDGYYYYYYYYYYGDDG",
        ],
        waiting: [
            "...GGGG......GGGG",
            "..GEEWWG....GEEWWG",
            "..GEEWWGGGGGGEEWWG",
            "..GWWWWGGGGGGWWWWG",
            ".GGGGGGGGGGGGGGGGGG",
            ".GPPDDDDDDDDDDDDPPG",
            ".GGYYYYYYYYYYYYYYGG",
            ".GYYLLLYYYYYYYYYYYG",
            ".YYYLLYYYYYYYYYYYYY",
            ".YYYYYYYYYYYYYYYYYY",
            ".GYYYYYYYYYYYYYYYYG",
            ".GDYYYYYYYYYYYYYYDG",
        ],
        asleep: [
            "...GGGG......GGGG",
            "..GGGGGG....GGGGGG",
            "..GDDDDGGGGGGDDDDG",
            ".GGGGGGGGGGGGGGGGGG",
            ".GPPGGGGGGGGGGGGPPG",
            ".GGGDDDDDDDDDDDDGGG",
            ".GGGYYYYYYYYYYYYGGG",
            ".GDGYYYYYYYYYYYYGDG",
            "DDDDGYYYYYYYYYYGDDDD",
        ],
        legs: [["..DDGG........GGDD", ".DDDD..........DDDD"], ["..DDGG........GGDD", "DDDD..........DDDD"],
               ["..DDGG........GGDD", "..DDDD..........DDDD"]])

    /// Its tail shoots up.
    static let cat = Design(
        id: "cat", name: "Cat",
        paints: ["C": 0xE9D3B0, "S": 0xCFB189, "B": 0x7A5844, "E": 0x3B7FB5, "N": 0xD9807E, "K": 0x2A2230], accent: "B",
        body: [
            "..B....B",
            "..BB..BB",
            "..BCCCCB",
            ".CCCCCCCC",
            ".CEKCCEKC",
            ".CEKCCEKC",
            ".BBNNBBCC",
            "..BBBBCCCCCCCCCC",
            "....SCCCCCCCCCCCB",
            "....CCCCCCCCCCCCBB",
            "....CCCCCCCCCCCC.BB",
            "....CCCCCCCCCCCC..BB",
            "....SCCCCCCCCCCS..BB",
            "....SSSSSSSSSSSS",
        ],
        waiting: [
            ".BB..BB.........BB",
            ".BBB.BBB........BB",
            ".BBCCCBB.........BB",
            ".CCCCCCC.........BB",
            "CEKKCEKKC.......BB",
            "CEKKCEKKC.......BB",
            "CCBNNBCCC......BB",
            ".CBBBBCCCCCCCCCBB",
            "....SCCCCCCCCCCC",
            "....CCCCCCCCCCCC",
            "....CCCCCCCCCCCC",
            "....CCCCCCCCCCCC",
            "....SCCCCCCCCCCS",
            "....SSSSSSSSSSSS",
        ],
        asleep: [
            "..B....B",
            "..BB..BBCCCCC",
            "..BCCCCBCCCCCCCC",
            ".CCCCCCCCCCCCCCCCC",
            ".CCCCCCCCCCCCCCCCCC",
            ".CKKCCKKCSCCCCCCCCC",
            ".BBNNBBCCSCCCCCCCCC",
            "..BBBBCCSCCCCCCCCBB",
            "..BBBBBBBBBBBBBBBB",
        ],
        legs: [["....SC.SC....SC.SC", "....SC.SC....SC.SC", "....BB.BB....BB.BB"],
               ["....SC.SC....SC.SC", "...SC...SC..SC...SC", "...BB...BB..BB...BB"],
               ["....SC.SC....SC.SC", ".....SCSC.....SCSC", ".....BBBB.....BBBB"]])

    /// Shouts boo.
    static let ghost = Design(
        id: "ghost", name: "Ghost", paints: ["W": 0xC9C6F2, "L": 0xE9E8FC, "S": 0x8F8AD0, "E": 0x2C2850, "P": 0xE9A3C4], accent: "S",
        body: [
            "......SSSSSSSS",
            "....SSWWWWWWWWSS",
            "...SWLLWWWWWWWWWS",
            "...SWLWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWEEWWWWEEWWWWWS",
            "..SWEEWWWWEEWWWWWS",
            "..SWEEWWWWEEWWWWWS",
            "..SPPWWEEWWPPWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
        ],
        waiting: [
            "......SSSSSSSS",
            "....SSWWWWWWWWSS",
            "SS.SWLLWWWWWWWWWS.SS",
            "SWSSWLWWWWWWWWWWSSWS",
            "SWWWEEWWWWEEWWWWWWWS",
            ".SWWEEWWWWEEWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SPPWEEEEWPPWWWWS",
            "..SWWWEEEEWWWWWWWS",
            "..SWWWEEEEWWWWWWWS",
            "..SWWWWEEWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
        ],
        asleep: [
            "......SSSSSSSS",
            "....SSWWWWWWWWSS",
            "...SWLLWWWWWWWWWS",
            "..SWWLWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWEEEWWWEEEWWWWS",
            "..SPPWWWWWWPPWWWWS",
            "..SWWWWWWWWWWWWWWS",
            ".SWWWWWWWWWWWWWWWWS",
            ".SWWWWWWWWWWWWWWWWS",
            "SWWWWWWWWWWWWWWWWWWS",
            "SSSSSSSSSSSSSSSSSSSS",
        ],
        legs: [["..SWWWSWWWWSSWWWWS", "..SWWS.SWWS..SWWS", "...SS...SS....SS"],
               ["..SWWWWSWWWSSWWWWS", "...SWWS.SWS..SWWWS", "....SS...S....SSS"],
               ["..SWWSWWWWSWWWSWWS", "..SWS.SWWS.SWS.SWS", "...S...SS...S...S"]])

    /// Stretches out its eyes. Asleep, it goes indoors.
    static let snail = Design(
        id: "snail", name: "Snail",
        paints: ["B": 0xE3BE8C, "D": 0xB98B58, "E": 0x80513A, "R": 0xCF5D6E, "Q": 0x97384F, "L": 0xEE9A9F], accent: "R",
        body: [
            "..........QQQQQQ",
            "........QQRRRRRRQQ",
            ".......QRRLLRRRRRRQ",
            ".E..E..QRLRQQQQRRRQ",
            ".B..B.QRRRQRRRRQRRRQ",
            ".B..B.QRRQRRQQRRQRRQ",
            ".BBBB.QRRQRQRRQRQRRQ",
            "BBBBBBQRRQRQRQRRQRRQ",
            "BEBBBBQRRQRRQRRRQRRQ",
            "BBBBBBBQRRQQRRRQRRQ",
            ".BBBBBBBQQRRQQQRRQ",
            "..BBBBBBBBQQQQQQQBB",
        ],
        waiting: [
            "EE..EE..............",
            "EE..EE",
            ".B..B.....QQQQQQ",
            ".B..B...QQRRRRRRQQ",
            ".B..B..QRRLLRRRRRRQ",
            ".B..B..QRLRQQQQRRRQ",
            ".B..B.QRRRQRRRRQRRRQ",
            ".BBBB.QRRQRRQQRRQRRQ",
            "BBBBBBQRRQRQRRQRQRRQ",
            "BBBBBBQRRQRQRQRRQRRQ",
            "BEEBBBQRRQRRQRRRQRRQ",
            "BEEBBBBQRRQQRRRQRRQ",
            ".BBBBBBBQQRRQQQRRQ",
            "..BBBBBBBBQQQQQQQBB",
        ],
        asleep: [
            "......QQQQQQ",
            "....QQRRRRRRQQ",
            "...QRRLLRRRRRRQ",
            "...QRLRQQQQRRRQ",
            "..QRRRQRRRRQRRRQ",
            "..QRRQRRQQRRQRRQ",
            "..QRRQRQRRQRQRRQ",
            "..QRRQRQRQRRQRRQ",
            "..QRRQRRQRRRQRRQ",
            "...QRRQQRRRQRRQ",
            "...QQQRRQQQRRQQ",
            "..DDDDQQQQQQDDDD",
        ],
        legs: [["..DBBBBBBBBBBBBBBBBB", "..DDDDDDDDDDDDDDDDDD"], ["..DBBBBBBBBBBBBBBBB", "..DDDDDDDDDDDDDDDDD"],
               [".DBBBBBBBBBBBBBBBBBB", ".DDDDDDDDDDDDDDDDDDD"]])

    /// Lights its lamp.
    static let robot = Design(
        id: "robot", name: "Robot",
        paints: ["M": 0xA7B4BF, "D": 0x66757F, "K": 0x1F2D33, "C": 0x5FE0C6, "A": 0x7D5350, "R": 0xFF5A4A, "Y": 0xFFD36B, "O": 0xE0A13C], accent: "D",
        body: [
            ".........AA",
            ".........AA",
            ".........DD",
            "...MMMMMMMMMMMMMM",
            "...MKKKKKKKKKKKKM",
            ".DDMKKCCKKKKCCKKMDD",
            ".DDMKKCCKKKKCCKKMDD",
            "...MKKKKKKKKKKKKM",
            "...MKKKKCCCCKKKKM",
            "...MMMMMMMMMMMMMM",
            ".....DDDDDDDDDD",
            "....MMMMMMMMMMMM",
            "....MMOOMMMMDDMM",
            "....MMMMMMMMMMMM",
        ],
        waiting: [
            "......Y.RRRR.Y",
            "........RRRR",
            "......Y..DD..Y",
            "...MMMMMMMMMMMMMM",
            "...MKKCCKKKKCCKKM",
            ".DDMKCCCCKKCCCCKMDD",
            ".DDMKCCCCKKCCCCKMDD",
            "...MKKCCKKKKCCKKM",
            "...MKKKKKCCKKKKKM",
            "...MMMMMMMMMMMMMM",
            ".....DDDDDDDDDD",
            "....MMMMMMMMMMMM",
            "....MMOOMMMMRRMM",
            "....MMMMMMMMMMMM",
        ],
        asleep: [
            ".........AA",
            ".........DD",
            "...MMMMMMMMMMMMMM",
            "...MKKKKKKKKKKKKM",
            "...MKKKKKKKKKKKKM",
            ".DDMKDDDDKKDDDDKMDD",
            ".DDMKKKKKKKKKKKKMDD",
            "...MKKKKKKKKKKKKM",
            "...MMMMMMMMMMMMMM",
            "....MMMMMMMMMMMM",
            "....MMOOMMMMDDMM",
            "...DDDDDDDDDDDDDD",
        ],
        legs: [[".....DDD....DDD", ".....DDD....DDD", "....KKKK....KKKK"], [".....DDD....DDD", "....KKKK....DDD", "............KKKK"],
               [".....DDD....DDD", ".....DDD....KKKK", "....KKKK"]])

    /// Each cell drawn two by two, then centred. `shut` turns an eye into a closed lid.
    private static func big(_ rows: [String], shut: Character? = nil) -> [String] {
        rows.flatMap { row -> [String] in
            func wide(_ row: String) -> String { "." + row.map { "\($0)\($0)" }.joined() }
            return [wide(shut.map { row.replacingOccurrences(of: String($0), with: "X") } ?? row), wide(row)]
        }
    }
}
