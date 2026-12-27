import Foundation

struct KeyboardLayoutConfig: Codable, Equatable {
    var name: String?
    var colWidths: [Double]
    var rowHeights: [Double]
    var height: Double
    var grid: [[String?]]

    // v0.8.0 拡張設定
    var bsHoldDelay: Double
    var bsRepeatInterval: Double
    var maxCandidates: Int
    var cursorStepWidth: Double
    var slotActions: [String: CustomKeyAction]
    var userDictionary: [UserDictionaryEntry]

    static let defaultSlotActions: [String: CustomKeyAction] = [
        "slot1": .parenPair,
        "slot2": .bracketPair,
        "slot3": .fixedText("ー"),
    ]

    init(
        name: String? = nil,
        colWidths: [Double],
        rowHeights: [Double],
        height: Double,
        grid: [[String?]],
        bsHoldDelay: Double = 0.50,
        bsRepeatInterval: Double = 0.10,
        maxCandidates: Int = 30,
        cursorStepWidth: Double = 7.0,
        slotActions: [String: CustomKeyAction] = defaultSlotActions,
        userDictionary: [UserDictionaryEntry] = []
    ) {
        self.name = name
        self.colWidths = colWidths
        self.rowHeights = rowHeights
        self.height = height
        self.grid = grid.map { row in row.map { KeyCatalog.normalizedID($0) } }
        self.bsHoldDelay = bsHoldDelay
        self.bsRepeatInterval = bsRepeatInterval
        self.maxCandidates = maxCandidates
        self.cursorStepWidth = cursorStepWidth
        self.slotActions = slotActions
        self.userDictionary = userDictionary
    }

    enum CodingKeys: String, CodingKey {
        case name, colWidths, rowHeights, height, grid
        case bsHoldDelay, bsRepeatInterval, maxCandidates, cursorStepWidth
        case slotActions, userDictionary
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try c.decodeIfPresent(String.self, forKey: .name)
        self.colWidths = try c.decode([Double].self, forKey: .colWidths)
        self.rowHeights = try c.decode([Double].self, forKey: .rowHeights)
        self.height = try c.decode(Double.self, forKey: .height)
        let rawGrid = try c.decode([[String?]].self, forKey: .grid)
        self.grid = rawGrid.map { row in row.map { KeyCatalog.normalizedID($0) } }
        self.bsHoldDelay = try c.decodeIfPresent(Double.self, forKey: .bsHoldDelay) ?? 0.50
        self.bsRepeatInterval = try c.decodeIfPresent(Double.self, forKey: .bsRepeatInterval) ?? 0.10
        self.maxCandidates = try c.decodeIfPresent(Int.self, forKey: .maxCandidates) ?? 30
        self.cursorStepWidth = try c.decodeIfPresent(Double.self, forKey: .cursorStepWidth) ?? 7.0
        self.slotActions = try c.decodeIfPresent([String: CustomKeyAction].self, forKey: .slotActions) ?? Self.defaultSlotActions
        self.userDictionary = try c.decodeIfPresent([UserDictionaryEntry].self, forKey: .userDictionary) ?? []
    }

    static let leftBasic = KeyboardLayoutConfig(
        name: "左手・カスタム",
        colWidths: [0.4, 0.9, 0.9, 0.9, 1.65],
        rowHeights: [0.9, 0.9, 0.9, 2.0],
        height: 300,
        grid: [
            ["bs",    "a",   "ka", "sa",   "slot1"],
            ["space", "ta",  "na", "ha",   "slot2"],
            ["enter", "ma",  "ya", "ra",   "slot3"],
            ["enter", "mod", "wa", "punc", "hand"],
        ]
    )

    static let rightBasic = KeyboardLayoutConfig(
        name: "右手・列1/5入替",
        colWidths: [1.65, 0.9, 0.9, 0.9, 0.4],
        rowHeights: [0.9, 0.9, 0.9, 2.0],
        height: 300,
        grid: [
            ["slot1", "a",   "ka", "sa",   "bs"],
            ["slot2", "ta",  "na", "ha",   "space"],
            ["slot3", "ma",  "ya", "ra",   "enter"],
            ["hand",  "mod", "wa", "punc", "enter"],
        ]
    )

    static let flat = KeyboardLayoutConfig(
        name: "均等",
        colWidths: [1.0, 1.0, 1.0, 1.0, 1.0],
        rowHeights: [1.0, 1.0, 1.0, 1.0],
        height: 260,
        grid: [
            ["bs",    "a",   "ka", "sa",   "slot1"],
            ["space", "ta",  "na", "ha",   "slot2"],
            ["enter", "ma",  "ya", "ra",   "slot3"],
            ["enter", "mod", "wa", "punc", "hand"],
        ]
    )

    func applyingPresetGeometry(_ preset: KeyboardLayoutConfig) -> KeyboardLayoutConfig {
        var copy = self
        copy.name = preset.name
        copy.colWidths = preset.colWidths
        copy.rowHeights = preset.rowHeights
        copy.height = preset.height
        copy.grid = preset.grid
        return copy
    }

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
