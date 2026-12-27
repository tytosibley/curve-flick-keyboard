import SwiftUI

struct KeyboardView: View {
    @Binding var config: KeyboardLayoutConfig
    var isEditing: Bool
    var hasComposingText: Bool
    @Binding var selectedCell: (r: Int, c: Int)?
    @Binding var isTrackpadMode: Bool

    var onCharInput: (String) -> Void
    var onSpace: () -> Void
    var onMoveCursor: (Int) -> Void
    var onEnter: () -> Void
    var onBackspace: () -> Void
    var onModifyLast: () -> Void
    var onCustomAction: (CustomKeyAction) -> Void
    var onSwapCol1And5: () -> Void
    var onCellSwap: (Int, Int, Int, Int) -> Void

    @State private var pressedKeyID: String? = nil
    @State private var popupText: String? = nil
    @State private var popupPoint: CGPoint = .zero

    // 空白ホールド・カーソル移動用
    @State private var spaceHoldTimer: DispatchWorkItem? = nil
    @State private var spaceLatestTranslationX: CGFloat = 0
    @State private var trackpadAnchorX: CGFloat = 0

    // バックスペース長押し連続削除用
    @State private var bsHoldWorkItem: DispatchWorkItem? = nil
    @State private var bsRepeatTimer: Timer? = nil
    @State private var bsDidRepeat = false

    private let spacing: CGFloat = 5
    private let flickThreshold: CGFloat = 26
    private let trackpadHoldDelay: TimeInterval = 0.22

    var body: some View {
        GeometryReader { geo in
            let cells = buildCellFrames(size: geo.size)

            ZStack(alignment: .topLeading) {
                ForEach(cells) { cell in
                    keyButtonView(cell: cell)
                        .frame(width: max(0, cell.rect.width), height: max(0, cell.rect.height))
                        .position(x: cell.rect.midX, y: cell.rect.midY)
                }

                if let text = popupText {
                    Text(text)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                        .frame(minWidth: 44, minHeight: 44)
                        .padding(.horizontal, 8)
                        .background(Color(white: 0.28), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.25), lineWidth: 1)
                        )
                        .position(
                            x: min(max(popupPoint.x, 28), geo.size.width - 28),
                            y: max(popupPoint.y - 42, 24)
                        )
                        .allowsHitTesting(false)
                }
            }
        }
        .onDisappear {
            cancelBackspaceRepeat()
            _ = endSpaceHold()
        }
    }

    @ViewBuilder
    private func keyButtonView(cell: CellFrame) -> some View {
        let def = cell.keyID.flatMap { KeyCatalog.all[$0] }
        let isSelected = selectedCell?.r == cell.r && selectedCell?.c == cell.c
        let isPressed = pressedKeyID == cell.id

        let bgColor: Color = {
            if def == nil { return Color.white.opacity(0.04) }
            if isSelected { return Color.accentColor.opacity(0.35) }
            if def?.role == .space && isTrackpadMode { return Color.accentColor.opacity(0.5) }
            if isPressed { return Color(white: 0.36) }
            if def?.role == .enter && hasComposingText && !isEditing {
                return Color.accentColor.opacity(0.55)
            }
            return def?.role == .char ? Color(white: 0.21) : Color(white: 0.16)
        }()

        let labelText: String = {
            guard let def = def else { return "" }
            if !isEditing && def.role == .space && isTrackpadMode {
                return "←→"
            }
            if !isEditing && hasComposingText {
                if def.role == .space { return "変換" }
                if def.role == .enter { return "確定" }
            }
            return def.displayLabel(slotActions: config.slotActions)
        }()

        let fontSize: CGFloat = {
            guard let role = def?.role else { return 14 }
            if !isEditing && hasComposingText && (role == .enter || role == .space) {
                return 13
            }
            switch role {
            case .char: return 22
            case .backspace, .enter, .hand: return 20
            case .slot1, .slot2, .slot3: return 16
            default: return 13
            }
        }()

        RoundedRectangle(cornerRadius: 10)
            .fill(bgColor)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color.accentColor : Color.white.opacity(0.07), lineWidth: isSelected ? 2 : 1)
            )
            .overlay {
                if def != nil {
                    Text(labelText)
                        .font(.system(size: fontSize, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                        .padding(.horizontal, 2)
                }
            }
            .opacity(isTrackpadMode && def?.role != .space ? 0.38 : 1.0)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if isEditing { return }
                        guard let def = def else { return }
                        pressedKeyID = cell.id

                        if def.role == .backspace {
                            beginBackspaceHoldIfNeeded()
                            return
                        }

                        if def.role == .space && !hasComposingText {
                            handleSpaceDragChanged(translationX: value.translation.width)
                            return
                        }

                        if def.role == .char, let chars = def.kana {
                            let dir = resolveFlickDirection(dx: value.translation.width, dy: value.translation.height)
                            let ch = (dir < chars.count && !chars[dir].isEmpty) ? chars[dir] : (chars.first ?? "")
                            popupText = ch
                            popupPoint = CGPoint(x: cell.rect.midX, y: cell.rect.minY)
                        }
                    }
                    .onEnded { value in
                        pressedKeyID = nil
                        popupText = nil
                        if isEditing {
                            handleEditTap(r: cell.r, c: cell.c)
                            return
                        }
                        guard let def = def else { return }

                        if def.role == .backspace {
                            let repeated = cancelBackspaceRepeat()
                            if !repeated {
                                onBackspace()
                            }
                            return
                        }

                        if def.role == .space {
                            let wasTrackpad = endSpaceHold()
                            if wasTrackpad { return }
                        }

                        handleKeyAction(def: def, dx: value.translation.width, dy: value.translation.height)
                    }
            )
    }

    // MARK: - Backspace Hold Repeat

    private func beginBackspaceHoldIfNeeded() {
        guard bsHoldWorkItem == nil, bsRepeatTimer == nil else { return }
        bsDidRepeat = false
        let delay = max(0.15, config.bsHoldDelay)
        let interval = max(0.03, config.bsRepeatInterval)
        let work = DispatchWorkItem {
            bsDidRepeat = true
            onBackspace()
            bsRepeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
                DispatchQueue.main.async {
                    onBackspace()
                }
            }
        }
        bsHoldWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    @discardableResult
    private func cancelBackspaceRepeat() -> Bool {
        bsHoldWorkItem?.cancel()
        bsHoldWorkItem = nil
        bsRepeatTimer?.invalidate()
        bsRepeatTimer = nil
        let did = bsDidRepeat
        bsDidRepeat = false
        return did
    }

    // MARK: - Space Hold Trackpad

    private func handleSpaceDragChanged(translationX: CGFloat) {
        spaceLatestTranslationX = translationX
        let stepWidth = CGFloat(max(2.0, config.cursorStepWidth))

        if isTrackpadMode {
            let delta = translationX - trackpadAnchorX
            let steps = Int(delta / stepWidth)
            if steps != 0 {
                onMoveCursor(steps)
                trackpadAnchorX += CGFloat(steps) * stepWidth
            }
            return
        }

        if spaceHoldTimer == nil {
            let work = DispatchWorkItem {
                trackpadAnchorX = spaceLatestTranslationX
                isTrackpadMode = true
            }
            spaceHoldTimer = work
            DispatchQueue.main.asyncAfter(deadline: .now() + trackpadHoldDelay, execute: work)
        }
    }

    private func endSpaceHold() -> Bool {
        spaceHoldTimer?.cancel()
        spaceHoldTimer = nil
        let wasTrackpad = isTrackpadMode
        isTrackpadMode = false
        return wasTrackpad
    }

    // MARK: - Edit & Key Actions

    private func handleEditTap(r: Int, c: Int) {
        if let prev = selectedCell {
            if prev.r == r && prev.c == c {
                selectedCell = nil
            } else {
                onCellSwap(prev.r, prev.c, r, c)
                selectedCell = nil
            }
        } else {
            selectedCell = (r: r, c: c)
        }
    }

    private func handleKeyAction(def: KeyDefinition, dx: CGFloat, dy: CGFloat) {
        switch def.role {
        case .char:
            guard let chars = def.kana else { return }
            let dir = resolveFlickDirection(dx: dx, dy: dy)
            let ch = (dir < chars.count && !chars[dir].isEmpty) ? chars[dir] : (chars.first ?? "")
            if !ch.isEmpty { onCharInput(ch) }
        case .backspace:
            onBackspace()
        case .space:
            onSpace()
        case .enter:
            onEnter()
        case .modifier:
            onModifyLast()
        case .slot1:
            onCustomAction(config.slotActions["slot1"] ?? .parenPair)
        case .slot2:
            onCustomAction(config.slotActions["slot2"] ?? .bracketPair)
        case .slot3:
            onCustomAction(config.slotActions["slot3"] ?? .fixedText("ー"))
        case .hand:
            onSwapCol1And5()
        }
    }

    /// 0: 中央, 1: 左, 2: 上, 3: 右, 4: 下
    private func resolveFlickDirection(dx: CGFloat, dy: CGFloat) -> Int {
        if hypot(dx, dy) < flickThreshold { return 0 }
        if abs(dx) >= abs(dy) {
            return dx < 0 ? 1 : 3
        }
        return dy < 0 ? 2 : 4
    }

    private struct CellFrame: Identifiable {
        let id: String
        let r: Int
        let c: Int
        let keyID: String?
        let rect: CGRect
    }

    private func buildCellFrames(size: CGSize) -> [CellFrame] {
        let rows = config.grid.count
        let cols = rows > 0 ? config.grid[0].count : 0
        guard rows > 0, cols > 0 else { return [] }

        let totalW = max(1, size.width - spacing * CGFloat(cols - 1))
        let totalH = max(1, size.height - spacing * CGFloat(rows - 1))

        let colSum = max(0.01, config.colWidths.reduce(0, +))
        let rowSum = max(0.01, config.rowHeights.reduce(0, +))

        var colXs: [CGFloat] = []
        var colWs: [CGFloat] = []
        var curX: CGFloat = 0
        for c in 0..<cols {
            let weight = c < config.colWidths.count ? config.colWidths[c] : 1.0
            let w = totalW * CGFloat(weight / colSum)
            colXs.append(curX)
            colWs.append(w)
            curX += w + spacing
        }

        var rowYs: [CGFloat] = []
        var rowHs: [CGFloat] = []
        var curY: CGFloat = 0
        for r in 0..<rows {
            let weight = r < config.rowHeights.count ? config.rowHeights[r] : 1.0
            let h = totalH * CGFloat(weight / rowSum)
            rowYs.append(curY)
            rowHs.append(h)
            curY += h + spacing
        }

        var skip = Array(repeating: Array(repeating: false, count: cols), count: rows)
        var frames: [CellFrame] = []

        for r in 0..<rows {
            for c in 0..<cols {
                if skip[r][c] { continue }
                let keyID = config.grid[r][c]
                var span = 1

                if !isEditing && keyID == "enter" {
                    while r + span < rows && config.grid[r + span][c] == "enter" {
                        skip[r + span][c] = true
                        span += 1
                    }
                }

                let h: CGFloat = (0..<span).reduce(0) { acc, i in
                    acc + rowHs[r + i] + (i > 0 ? spacing : 0)
                }
                let rect = CGRect(x: colXs[c], y: rowYs[r], width: colWs[c], height: h)
                frames.append(CellFrame(id: "\(r)-\(c)-\(keyID ?? "empty")", r: r, c: c, keyID: keyID, rect: rect))
            }
        }
        return frames
    }
}
