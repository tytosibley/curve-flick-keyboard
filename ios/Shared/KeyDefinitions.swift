import Foundation

enum KeyRole: String, Codable {
    case char
    case backspace
    case space
    case enter
    case modifier
    case modeKana
    case modeABC
    case modeNum
    case hand
}

enum KeyboardInputMode: String, Codable {
    case kana
    case abc
    case num

    var label: String {
        switch self {
        case .kana: return "かな"
        case .abc: return "ABC"
        case .num: return "数字"
        }
    }
}

struct KeyDefinition {
    let id: String
    let role: KeyRole
    let label: String
    /// [center, left, up, right, down]
    let kana: [String]?
    let abc: [String]?
    let num: [String]?

    func flickChars(for mode: KeyboardInputMode) -> [String]? {
        switch mode {
        case .kana: return kana
        case .abc: return abc
        case .num: return num
        }
    }

    func displayLabel(for mode: KeyboardInputMode) -> String {
        guard role == .char, let chars = flickChars(for: mode), let first = chars.first, !first.isEmpty else {
            return label
        }
        if mode == .abc && id != "a" && id != "wa" && id != "punc" {
            return first.uppercased()
        }
        return first
    }
}

enum KeyCatalog {
    static let all: [String: KeyDefinition] = [
        "bs":    KeyDefinition(id: "bs",    role: .backspace, label: "⌫",   kana: nil,                         abc: nil,                        num: nil),
        "space": KeyDefinition(id: "space", role: .space,     label: "空白", kana: nil,                         abc: nil,                        num: nil),
        "enter": KeyDefinition(id: "enter", role: .enter,     label: "⏎",   kana: nil,                         abc: nil,                        num: nil),
        "mod":   KeyDefinition(id: "mod",   role: .modifier,  label: "ﾞﾟ小", kana: nil,                         abc: nil,                        num: nil),
        "a":     KeyDefinition(id: "a",     role: .char,      label: "あ",   kana: ["あ", "い", "う", "え", "お"], abc: ["@", "#", "/", "_", "&"],  num: ["1", "", "", "", ""]),
        "ka":    KeyDefinition(id: "ka",    role: .char,      label: "か",   kana: ["か", "き", "く", "け", "こ"], abc: ["a", "b", "c", "", ""],    num: ["2", "", "", "", ""]),
        "sa":    KeyDefinition(id: "sa",    role: .char,      label: "さ",   kana: ["さ", "し", "す", "せ", "そ"], abc: ["d", "e", "f", "", ""],    num: ["3", "", "", "", ""]),
        "ta":    KeyDefinition(id: "ta",    role: .char,      label: "た",   kana: ["た", "ち", "つ", "て", "と"], abc: ["g", "h", "i", "", ""],    num: ["4", "", "", "", ""]),
        "na":    KeyDefinition(id: "na",    role: .char,      label: "な",   kana: ["な", "に", "ぬ", "ね", "の"], abc: ["j", "k", "l", "", ""],    num: ["5", "", "", "", ""]),
        "ha":    KeyDefinition(id: "ha",    role: .char,      label: "は",   kana: ["は", "ひ", "ふ", "へ", "ほ"], abc: ["m", "n", "o", "", ""],    num: ["6", "", "", "", ""]),
        "ma":    KeyDefinition(id: "ma",    role: .char,      label: "ま",   kana: ["ま", "み", "む", "め", "も"], abc: ["p", "q", "r", "s", ""],   num: ["7", "", "", "", ""]),
        "ya":    KeyDefinition(id: "ya",    role: .char,      label: "や",   kana: ["や", "（", "ゆ", "）", "よ"], abc: ["t", "u", "v", "", ""],    num: ["8", "", "", "", ""]),
        "ra":    KeyDefinition(id: "ra",    role: .char,      label: "ら",   kana: ["ら", "り", "る", "れ", "ろ"], abc: ["w", "x", "y", "z", ""],   num: ["9", "", "", "", ""]),
        "wa":    KeyDefinition(id: "wa",    role: .char,      label: "わ",   kana: ["わ", "を", "ん", "ー", "〜"], abc: ["'", "\"", ":", ";", ""],  num: ["0", "(", ")", "-", "+"]),
        "punc":  KeyDefinition(id: "punc",  role: .char,      label: "、。", kana: ["、", "。", "？", "！", "…"], abc: [".", ",", "?", "!", ""],   num: [".", ",", "?", "!", "*"]),
        "num":   KeyDefinition(id: "num",   role: .modeNum,   label: "☆123", kana: nil,                         abc: nil,                        num: nil),
        "abc":   KeyDefinition(id: "abc",   role: .modeABC,   label: "ABC",  kana: nil,                         abc: nil,                        num: nil),
        "kana":  KeyDefinition(id: "kana",  role: .modeKana,  label: "かな", kana: nil,                         abc: nil,                        num: nil),
        "hand":  KeyDefinition(id: "hand",  role: .hand,      label: "🖐",   kana: nil,                         abc: nil,                        num: nil),
    ]

    static let modifierCycle: [Character: Character] = {
        let groups: [[Character]] = [
            ["あ", "ぁ"], ["い", "ぃ"], ["う", "ぅ", "ゔ"], ["え", "ぇ"], ["お", "ぉ"],
            ["か", "が"], ["き", "ぎ"], ["く", "ぐ"], ["け", "げ"], ["こ", "ご"],
            ["さ", "ざ"], ["し", "じ"], ["す", "ず"], ["せ", "ぜ"], ["そ", "ぞ"],
            ["た", "だ"], ["ち", "ぢ"], ["つ", "っ", "づ"], ["て", "で"], ["と", "ど"],
            ["は", "ば", "ぱ"], ["ひ", "び", "ぴ"], ["ふ", "ぶ", "ぷ"], ["へ", "べ", "ぺ"], ["ほ", "ぼ", "ぽ"],
            ["や", "ゃ"], ["ゆ", "ゅ"], ["よ", "ょ"],
            ["わ", "ゎ"],
            ["a", "A"], ["b", "B"], ["c", "C"], ["d", "D"], ["e", "E"],
            ["f", "F"], ["g", "G"], ["h", "H"], ["i", "I"], ["j", "J"],
            ["k", "K"], ["l", "L"], ["m", "M"], ["n", "N"], ["o", "O"],
            ["p", "P"], ["q", "Q"], ["r", "R"], ["s", "S"], ["t", "T"],
            ["u", "U"], ["v", "V"], ["w", "W"], ["x", "X"], ["y", "Y"], ["z", "Z"],
        ]
        var map: [Character: Character] = [:]
        for group in groups {
            for i in group.indices {
                map[group[i]] = group[(i + 1) % group.count]
            }
        }
        return map
    }()
}
