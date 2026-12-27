import Foundation

enum KeyRole: String, Codable {
    case char
    case backspace
    case space
    case enter
    case modifier
    case slot1
    case slot2
    case slot3
    case hand
}

/// カスタムスロット（旧 ☆123 / ABC / かな）に割り当てられる機能
enum CustomKeyAction: Codable, Equatable, Hashable {
    case parenPair          // () 入力して中にカーソル移動
    case bracketPair        // 「」 入力して中にカーソル移動
    case doubleBracketPair  // 『』 入力して中にカーソル移動
    case squareBracketPair  // 【】 入力して中にカーソル移動
    case cursorLeft         // ←
    case cursorRight        // →
    case newline            // 改行
    case fixedText(String)  // 任意の特定文字・定型文
    case empty              // 割り当てなし

    var displayLabel: String {
        switch self {
        case .parenPair: return "()"
        case .bracketPair: return "「」"
        case .doubleBracketPair: return "『』"
        case .squareBracketPair: return "【】"
        case .cursorLeft: return "←"
        case .cursorRight: return "→"
        case .newline: return "改行"
        case .fixedText(let s): return s.isEmpty ? "文字" : s
        case .empty: return "−"
        }
    }

    var shortName: String {
        switch self {
        case .parenPair: return "() 中へ"
        case .bracketPair: return "「」 中へ"
        case .doubleBracketPair: return "『』 中へ"
        case .squareBracketPair: return "【】 中へ"
        case .cursorLeft: return "← 移動"
        case .cursorRight: return "→ 移動"
        case .newline: return "改行"
        case .fixedText(let s): return "文字:\(s)"
        case .empty: return "なし"
        }
    }

    static let presets: [CustomKeyAction] = [
        .parenPair,
        .bracketPair,
        .doubleBracketPair,
        .squareBracketPair,
        .cursorLeft,
        .cursorRight,
        .newline,
        .fixedText("ー"),
        .fixedText("…"),
        .fixedText("・"),
        .fixedText("ｗ"),
        .fixedText("！？"),
        .fixedText("〜"),
        .empty,
    ]
}

struct UserDictionaryEntry: Codable, Equatable, Identifiable, Hashable {
    var id: UUID = UUID()
    var reading: String
    var word: String
}

struct KeyDefinition {
    let id: String
    let role: KeyRole
    let label: String
    /// [center, left, up, right, down]
    let kana: [String]?

    func displayLabel(slotActions: [String: CustomKeyAction]) -> String {
        switch role {
        case .slot1: return (slotActions["slot1"] ?? .parenPair).displayLabel
        case .slot2: return (slotActions["slot2"] ?? .bracketPair).displayLabel
        case .slot3: return (slotActions["slot3"] ?? .fixedText("ー")).displayLabel
        default: return label
        }
    }
}

enum KeyCatalog {
    static let all: [String: KeyDefinition] = [
        "bs":    KeyDefinition(id: "bs",    role: .backspace, label: "⌫",   kana: nil),
        "space": KeyDefinition(id: "space", role: .space,     label: "空白", kana: nil),
        "enter": KeyDefinition(id: "enter", role: .enter,     label: "⏎",   kana: nil),
        "mod":   KeyDefinition(id: "mod",   role: .modifier,  label: "ﾞﾟ小", kana: nil),
        "a":     KeyDefinition(id: "a",     role: .char,      label: "あ",   kana: ["あ", "い", "う", "え", "お"]),
        "ka":    KeyDefinition(id: "ka",    role: .char,      label: "か",   kana: ["か", "き", "く", "け", "こ"]),
        "sa":    KeyDefinition(id: "sa",    role: .char,      label: "さ",   kana: ["さ", "し", "す", "せ", "そ"]),
        "ta":    KeyDefinition(id: "ta",    role: .char,      label: "た",   kana: ["た", "ち", "つ", "て", "と"]),
        "na":    KeyDefinition(id: "na",    role: .char,      label: "な",   kana: ["な", "に", "ぬ", "ね", "の"]),
        "ha":    KeyDefinition(id: "ha",    role: .char,      label: "は",   kana: ["は", "ひ", "ふ", "へ", "ほ"]),
        "ma":    KeyDefinition(id: "ma",    role: .char,      label: "ま",   kana: ["ま", "み", "む", "め", "も"]),
        "ya":    KeyDefinition(id: "ya",    role: .char,      label: "や",   kana: ["や", "（", "ゆ", "）", "よ"]),
        "ra":    KeyDefinition(id: "ra",    role: .char,      label: "ら",   kana: ["ら", "り", "る", "れ", "ろ"]),
        "wa":    KeyDefinition(id: "wa",    role: .char,      label: "わ",   kana: ["わ", "を", "ん", "ー", "〜"]),
        "punc":  KeyDefinition(id: "punc",  role: .char,      label: "、。", kana: ["、", "。", "？", "！", "…"]),
        "slot1": KeyDefinition(id: "slot1", role: .slot1,     label: "()",   kana: nil),
        "slot2": KeyDefinition(id: "slot2", role: .slot2,     label: "「」", kana: nil),
        "slot3": KeyDefinition(id: "slot3", role: .slot3,     label: "ー",   kana: nil),
        "hand":  KeyDefinition(id: "hand",  role: .hand,      label: "🖐",   kana: nil),
    ]

    /// 旧バージョンのキーID（num/abc/kana）を新スロットIDへ正規化
    static func normalizedID(_ raw: String?) -> String? {
        switch raw {
        case "num": return "slot1"
        case "abc": return "slot2"
        case "kana": return "slot3"
        default: return raw
        }
    }

    static let modifierCycle: [Character: Character] = {
        let groups: [[Character]] = [
            ["あ", "ぁ"], ["い", "ぃ"], ["う", "ぅ", "ゔ"], ["え", "ぇ"], ["お", "ぉ"],
            ["か", "が"], ["き", "ぎ"], ["く", "ぐ"], ["け", "げ"], ["こ", "ご"],
            ["さ", "ざ"], ["し", "じ"], ["す", "ず"], ["せ", "ぜ"], ["そ", "ぞ"],
            ["た", "だ"], ["ち", "ぢ"], ["つ", "っ", "づ"], ["て", "で"], ["と", "ど"],
            ["は", "ば", "ぱ"], ["ひ", "び", "ぴ"], ["ふ", "ぶ", "ぷ"], ["へ", "べ", "ぺ"], ["ほ", "ぼ", "ぽ"],
            ["や", "ゃ"], ["ゆ", "ゅ"], ["よ", "ょ"],
            ["わ", "ゎ"],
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
