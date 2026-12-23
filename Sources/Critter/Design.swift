import SwiftUI

/// How one critter looks, as rows of letters: each letter is a cell, painted from `paints`, and anything else is clear.
///
/// A design is up to 20 cells wide and 17 tall, stands on the bottom row, and faces left or straight ahead.
/// To add one, write it below and list it in `all`.
struct Design: Identifiable {
    /// One moment of an act.
    struct Beat {
        let hold: TimeInterval
        let body: [String]
    }

    static let width = 20, height = 17

    /// Saved in settings, so it must never change.
    let id: String
    let name: String
    let paints: [Character: Int]
    /// Which paint its snores and its dot for a working chat use.
    let accent: Character
    /// Tips its head round the edge to peek, instead of standing half hidden.
    var leans = false
    /// How fast it walks, next to everyone else.
    var pace = 1.0
    let body: [String]
    /// Instead of `body` while a chat is waiting.
    let waiting: [String]
    /// Played over and over while it's out with a chat waiting. It holds `waiting` everywhere else.
    var act: [Beat] = []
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
                "id": design.id, "name": design.name, "accent": String(design.accent), "leans": design.leans, "pace": design.pace,
                "paints": Dictionary(uniqueKeysWithValues: design.paints.map { (String($0), String(format: "#%06X", $1)) }),
                "act": design.act.map { ["hold": $0.hold, "rows": $0.body] },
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

    /// A postie. It holds up a letter.
    static let pigeon = Design(
        id: "pigeon", name: "Pigeon",
        paints: ["H": 0x6F86A8, "E": 0x1B1E2B, "I": 0xE6EEFA, "K": 0x38445E, "W": 0x8FA6C6, "B": 0xA9BCD6, "T": 0x55698B, "G": 0x3FAE8C, "V": 0x8E6CC0, "C": 0xC9A7D8, "F": 0xE8705F, "P": 0xFFF9EA, "Q": 0xB79A67, "R": 0xE5484D, "M": 0xA8713F, "N": 0x7C4F2A, "D": 0x8E2A30], accent: "H",
        body: [
            ".......RRRR",
            ".....RRRRRRR",
            "...DDDDDRRRR",
            ".....HIEHHHH",
            "...KKHEEHHHH",
            "....KHHHHHHH",
            "......GGGGGG",
            ".....VVVVVVNB",
            "....CCVVVVBBNBBB",
            "....CCCCBBBPPPPPBB",
            "....CCCCBBNNNNNNNBB",
            "....CCCCBBMMMRMMMWTT",
            ".....CCCBBMMMMMMMTTT",
            "......CCBBNNNNNNNT",
            "........BBBBBB",
        ],
        waiting: [
            ".........RRRR",
            ".......RRRRRRR",
            ".....DDDDDRRRR",
            ".......HIEHHHH",
            ".....KKHEEHHHH",
            ".....KKHHHHHHH",
            "QQQQQQQQGGGGG",
            "QQPPPPQQVVVVNBB",
            "QPQPPQPQVVVVBNBBB",
            "QPPQQPPQCCBBBBBBBB",
            "QPPPPPPQCCBNNNNNNBB",
            "QQQQQQQQCCBMMRRMMWTT",
            "........CCBMMMMMMTTT",
            "........CCBNNNNNNT",
            "..........BBBBBB",
        ],
        asleep: [
            ".....RRRRR",
            "....RRRRRRR",
            "..DDDDDRRRR",
            "....HHHHHHH",
            "..KKHKKKHHH",
            "...KHHHHHHHBB",
            "....GGGGGGGNBBB",
            "...VVVVVVVBBNBBBB",
            "..CCCVVVVBNNNNNNNBB",
            "..CCCCCBBBMMMRMMMWTT",
            "..CCCCCBBBMMMMMMMTTT",
            "...CCCBBBBNNNNNNNT",
        ],
        legs: [["..........F...F", "........FFF.FFF"],
               ["..........F...F", ".......FFF....F"],
               ["..........F...F", "..........FFFF"]])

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

    /// Arches its back and its tail shoots up.
    static let cat = Design(
        id: "cat", name: "Cat",
        paints: ["G": 0x939BAE, "D": 0x5E667C, "L": 0xE4E7EE, "E": 0xA6DB5C, "K": 0x20222C, "N": 0xEA8F98], accent: "D",
        body: [
            "DD......DD",
            "DGD....DGD.......DD",
            "DGGDGDGGGD.......GG",
            "GGGDGDGGGG.......DD",
            "GEKGGGEKGG.......GG",
            "GEKGGGEKGG......DD",
            "GGLNNLGGGG.....GGG",
            "GLLLLLLGGDGGDGGDG",
            ".LLLLLLGGDGGDGGDG",
            "..GLLGGGGDGGDGGDG",
            "...LLGGGGGGGGGGGG",
            "...LLGGGGGGGGGGGG",
        ],
        waiting: [
            "DD......DD......DDD",
            "DGD....DGD.....DGGGD",
            "DGGDGDGGGD.....GDDDG",
            "GGGDGDGGGG.....GGGGG",
            "KKKGGKKKGG.....GDDDG",
            "KEKGGKEKGG.DGGDGGGGG",
            "EEENNEEEGGGDGGDGDDDG",
            "GLLKKLLGGDGDGGDGDGG",
            "GLLKKLLGGDGDGGDGDG",
            ".LLLLLGGGDGGDGGDG",
            "...LLGGGGDGGDGGDG",
            "...LLGGGGGGGGGGGG",
            "...LLGGGG....GGGG",
        ],
        asleep: [
            "DD......DD",
            "DGD....DGDGDGGDG",
            "DGGDGDGGGDGDGGDGGD",
            "GGGDGDGGGGGDGGDGGDG",
            "GKKGGGKKGGGDGGDGGDGG",
            "GGLNNLGGGGGGGGGGGGGG",
            "GLLLLLLGGGGGGGGGGGGG",
            ".LLLLLDDGGDDGGDDGGDD",
        ],
        legs: [["...GG.GG....GG.GG", "...GG.GG....GG.GG", "...LL.LL....LL.LL"],
               ["...GG.GG....GG.GG", "..GG...GG..GG...GG", "..LL...LL..LL...LL"],
               ["...GG.GG....GG.GG", "....GGGG.....GGGG", "....LLLL.....LLLL"]])

    /// Lifts its lantern.
    static let ghost = Design(
        id: "ghost", name: "Ghost",
        paints: ["W": 0xBDEAD1, "L": 0xE9FBF2, "S": 0x57A985, "E": 0x17402F, "P": 0xF5A7A0, "R": 0xF0637A, "N": 0x6B4F3A, "Y": 0xFFC83D, "Z": 0xB89A5E], accent: "S",
        body: [
            "......SSSSSSSS",
            "....SSWWWWWWWWSS",
            "...SWLLWWWWWWWWWS",
            "...SWLWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWEEWWWWEEWWWWWS",
            "..SWEEWWWWEEWWWWWS",
            ".NNWEEWWWWEEWWWWWS",
            "NNNNPWWEEWWWPPWWWS",
            "NZZNWWWWWWWWWWWWWS",
            "NZZNWWWWWWWWWWWWWS",
            "NNNNWWWWWWWWWWWWWS",
        ],
        waiting: [
            "......SSSSSSSS",
            ".YY.SSWWWWWWWWSS",
            "...SWLLWWWWWWWWWS",
            ".NNSWLWWWWWWWWWWS",
            "NNNNWWWWWWWWWWWWWS",
            "NYYNWEEWWWWEEWWWWS",
            "NYYNWEEWWWWEEWWWWS",
            "NNNNWEEWWWWEEWWWWS",
            "..SWPPWEEEEWWPPWWS",
            ".YYWWWWWRRWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
            "..SWWWWWWWWWWWWWWS",
        ],
        act: [
            Beat(hold: 0.6, body: [
                "......SSSSSSSS",
                ".YY.SSWWWWWWWWSS",
                "...SWLLWWWWWWWWWS",
                ".NNSWLWWWWWWWWWWS",
                "NNNNWWWWWWWWWWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NNNNWEEWWWWEEWWWWS",
                "..SWPPWEEEEWWPPWWS",
                ".YYWWWWWRRWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
            ]),
            Beat(hold: 0.2, body: [
                "......SSSSSSSS",
                "....SSWWWWWWWWSS",
                "...SWLLWWWWWWWWWS",
                ".NNSWLWWWWWWWWWWS",
                "NNNNWWWWWWWWWWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NNNNWEEWWWWEEWWWWS",
                "..SWPPWEEEEWWPPWWS",
                "..SWWWWWRRWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
            ]),
            Beat(hold: 0.3, body: [
                "......SSSSSSSS",
                ".YY.SSWWWWWWWWSS",
                "...SWLLWWWWWWWWWS",
                ".NNSWLWWWWWWWWWWS",
                "NNNNWWWWWWWWWWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NNNNWEEWWWWEEWWWWS",
                "..SWPPWEEEEWWPPWWS",
                ".YYWWWWWRRWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
            ]),
            Beat(hold: 0.2, body: [
                "......SSSSSSSS",
                "....SSWWWWWWWWSS",
                "...SWLLWWWWWWWWWS",
                ".NNSWLWWWWWWWWWWS",
                "NNNNWWWWWWWWWWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NYYNWEEWWWWEEWWWWS",
                "NNNNWEEWWWWEEWWWWS",
                "..SWPPWEEEEWWPPWWS",
                "..SWWWWWRRWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
                "..SWWWWWWWWWWWWWWS",
            ]),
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
        paints: ["M": 0x86D3C3, "D": 0x3E8C81, "K": 0x17292E, "C": 0xFFD76A, "A": 0xA65348, "R": 0xFF5A4A, "Y": 0xFFC94D, "O": 0xF4F1E4], accent: "D", leans: true,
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
        legs: [[".....MMM....MMM", ".....MMM....MMM", "....DDDD....DDDD"],
               [".....MMM....MMM", "....DDDD....MMM", "............DDDD"],
               [".....MMM....MMM", ".....MMM....DDDD", "....DDDD"]])

    /// Each cell drawn two by two, then centred. `shut` turns an eye into a closed lid.
    private static func big(_ rows: [String], shut: Character? = nil) -> [String] {
        rows.flatMap { row -> [String] in
            func wide(_ row: String) -> String { "." + row.map { "\($0)\($0)" }.joined() }
            return [wide(shut.map { row.replacingOccurrences(of: String($0), with: "X") } ?? row), wide(row)]
        }
    }
}
