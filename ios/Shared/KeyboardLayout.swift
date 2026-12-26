import Foundation

struct KeyboardLayoutConfig: Codable, Equatable {
    var name: String?
    var colWidths: [Double]
    var rowHeights: [Double]
    var height: Double
    var grid: [[String?]]

    static let leftBasic = KeyboardLayoutConfig(
        name: "左手・カスタム",
        colWidths: [0.4, 0.9, 0.9, 0.9, 1.65],
        rowHeights: [0.9, 0.9, 0.9, 2.0],
        height: 300,
        grid: [
            ["bs",    "a",   "ka", "sa",   "num"],
            ["space", "ta",  "na", "ha",   "abc"],
            ["enter", "ma",  "ya", "ra",   "kana"],
            ["enter", "mod", "wa", "punc", "hand"],
        ]
    )

    static let rightBasic = KeyboardLayoutConfig(
        name: "右手・列1/5入替",
        colWidths: [1.65, 0.9, 0.9, 0.9, 0.4],
        rowHeights: [0.9, 0.9, 0.9, 2.0],
        height: 300,
        grid: [
            ["num",  "a",   "ka", "sa",   "bs"],
            ["abc",  "ta",  "na", "ha",   "space"],
            ["kana", "ma",  "ya", "ra",   "enter"],
            ["hand", "mod", "wa", "punc", "enter"],
        ]
    )

    static let flat = KeyboardLayoutConfig(
        name: "均等",
        colWidths: [1.0, 1.0, 1.0, 1.0, 1.0],
        rowHeights: [1.0, 1.0, 1.0, 1.0],
        height: 260,
        grid: [
            ["bs",    "a",   "ka", "sa",   "num"],
            ["space", "ta",  "na", "ha",   "abc"],
            ["enter", "ma",  "ya", "ra",   "kana"],
            ["enter", "mod", "wa", "punc", "hand"],
        ]
    )

    mutating func swapCells(r1: Int, c1: Int, r2: Int, c2: Int) {
        guard grid.indices.contains(r1), grid.indices.contains(r2),
              grid[r1].indices.contains(c1), grid[r2].indices.contains(c2),
              !(r1 == r2 && c1 == c2) else { return }
        let tmp = grid[r1][c1]
        grid[r1][c1] = grid[r2][c2]
        grid[r2][c2] = tmp
    }

    /// 🖐キー用：列1（index 0）と列5（index 4）を列幅ごと入れ替え
    mutating func swapCol1And5() {
        for r in grid.indices where grid[r].count >= 5 {
            let tmp = grid[r][0]
            grid[r][0] = grid[r][4]
            grid[r][4] = tmp
        }
        if colWidths.count >= 5 {
            let tmpW = colWidths[0]
            colWidths[0] = colWidths[4]
            colWidths[4] = tmpW
        }
    }

    mutating func mirror() {
        grid = grid.map { $0.reversed() }
        colWidths.reverse()
    }
}

enum LayoutStore {
    static let appGroupID = "group.com.evac.curveflick"
    static let storageKey = "curveflick_layout_v5"

    private static var defaults: UserDefaults {
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) != nil,
           let shared = UserDefaults(suiteName: appGroupID) {
            return shared
        }
        return .standard
    }

    static func load() -> KeyboardLayoutConfig {
        guard let data = defaults.data(forKey: storageKey),
              let config = try? JSONDecoder().decode(KeyboardLayoutConfig.self, from: data),
              !config.grid.isEmpty,
              !config.colWidths.isEmpty,
              !config.rowHeights.isEmpty else {
            return .leftBasic
        }
        return config
    }

    static func save(_ config: KeyboardLayoutConfig) {
        if let data = try? JSONEncoder().encode(config) {
            defaults.set(data, forKey: storageKey)
        }
    }

    static func toJSONString(_ config: KeyboardLayoutConfig) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(config) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func fromJSONString(_ json: String) -> KeyboardLayoutConfig? {
        guard let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(KeyboardLayoutConfig.self, from: data)
    }
}
