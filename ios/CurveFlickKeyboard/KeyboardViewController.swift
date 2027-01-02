import UIKit
import SwiftUI
import KanaKanjiConverterModuleWithDefaultDictionary

@objc(KeyboardViewController)
final class KeyboardViewController: UIInputViewController {
    private var heightConstraint: NSLayoutConstraint?
    private var hostingController: UIHostingController<KeyboardHostContainer>?
    private let engine = JapaneseConversionEngine()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.05, alpha: 1.0)
        setupKeyboardView()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let latest = LayoutStore.load()
        engine.maxCandidates = latest.maxCandidates
        engine.applyUserDictionary(latest.userDictionary)
        updateHeight(latest.height, isEditing: false)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if let raw = engine.commitRaw() {
            textDocumentProxy.insertText(raw)
        }
        engine.commitLearning()
    }

    private func syncMarkedText() {
        let composing = engine.composingString
        if composing.isEmpty {
            textDocumentProxy.setMarkedText("", selectedRange: NSRange(location: 0, length: 0))
            textDocumentProxy.unmarkText()
        } else {
            textDocumentProxy.setMarkedText(
                composing,
                selectedRange: NSRange(location: composing.utf16.count, length: 0)
            )
        }
    }

    private func commitText(_ text: String) {
        textDocumentProxy.insertText(text)
        syncMarkedText()
    }

    private func performCustomAction(_ action: CustomKeyAction) {
        switch action {
        case .parenPair:
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.insertText("()")
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        case .bracketPair:
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.insertText("「」")
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        case .doubleBracketPair:
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.insertText("『』")
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        case .squareBracketPair:
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.insertText("【】")
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        case .cursorLeft:
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
        case .cursorRight:
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.adjustTextPosition(byCharacterOffset: 1)
        case .newline:
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.insertText("\n")
        case .fixedText(let str):
            guard !str.isEmpty else { return }
            if let raw = engine.commitRaw() { textDocumentProxy.insertText(raw) }
            textDocumentProxy.insertText(str)
        case .empty:
            break
        }
        syncMarkedText()
    }

    private func setupKeyboardView() {
        let initialConfig = LayoutStore.load()
        engine.maxCandidates = initialConfig.maxCandidates
        engine.applyUserDictionary(initialConfig.userDictionary)

        let rootView = KeyboardHostContainer(
            initialConfig: initialConfig,
            engine: engine,
            onCharInput: { [weak self] text in
                guard let self = self else { return }
                self.engine.insertKana(text)
                self.syncMarkedText()
            },
            onSpace: { [weak self] in
                guard let self = self else { return }
                if let committed = self.engine.commitFirstCandidateOrRaw() {
                    self.commitText(committed)
                } else {
                    self.engine.clearPostPredictions()
                    self.textDocumentProxy.insertText("　")
                }
            },
            onMoveCursor: { [weak self] offset in
                self?.engine.clearPostPredictions()
                self?.textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
            },
            onEnter: { [weak self] in
                guard let self = self else { return }
                if let raw = self.engine.commitRaw() {
                    self.commitText(raw)
                } else {
                    self.engine.clearPostPredictions()
                    self.textDocumentProxy.insertText("\n")
                }
            },
            onBackspace: { [weak self] in
                guard let self = self else { return }
                if self.engine.deleteBackward() {
                    self.syncMarkedText()
                } else {
                    self.textDocumentProxy.deleteBackward()
                }
            },
            onModifyLast: { [weak self] in
                guard let self = self else { return }
                if self.engine.modifyLastCharacter() {
                    self.syncMarkedText()
                    return
                }
                guard let context = self.textDocumentProxy.documentContextBeforeInput,
                      let last = context.last,
                      let next = KeyCatalog.modifierCycle[last] else { return }
                self.textDocumentProxy.deleteBackward()
                self.textDocumentProxy.insertText(String(next))
            },
            onCustomAction: { [weak self] action in
                self?.performCustomAction(action)
            },
            onSelectCandidate: { [weak self] candidate in
                guard let self = self else { return }
                let committed = self.engine.selectCandidate(candidate)
                self.commitText(committed)
            },
            onSelectPrediction: { [weak self] pred in
                guard let self = self else { return }
                let text = self.engine.selectPostPrediction(pred)
                self.textDocumentProxy.insertText(text)
            },
            onCommitRaw: { [weak self] in
                guard let self = self else { return }
                if let raw = self.engine.commitRaw() {
                    self.commitText(raw)
                }
            },
            onHeightChanged: { [weak self] height, isEditing in
                self?.updateHeight(height, isEditing: isEditing)
            },
            showGlobeKey: needsInputModeSwitchKey,
            onAdvanceKeyboard: { [weak self] in
                guard let self = self else { return }
                if let raw = self.engine.commitRaw() {
                    self.textDocumentProxy.insertText(raw)
                }
                self.advanceToNextInputMode()
            }
        )

        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false

        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)

        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        hostingController = host
        updateHeight(initialConfig.height, isEditing: false)
    }

    private func updateHeight(_ height: Double, isEditing: Bool) {
        let headerHeight: CGFloat = isEditing ? 164 : 42
        let chromeHeight: CGFloat = 36
        let desired = CGFloat(height) + headerHeight + chromeHeight
        let total = isEditing ? min(desired, 540) : desired

        if let hc = heightConstraint {
            hc.constant = total
        } else {
            let hc = view.heightAnchor.constraint(equalToConstant: total)
            hc.priority = UILayoutPriority(999)
            hc.isActive = true
            heightConstraint = hc
        }
    }
}

private enum InlineEditTab: Int, CaseIterable {
    case swap
    case cols
    case rows
    case tuning
    case slots
    case dict

    var title: String {
        switch self {
        case .swap: return "入替"
        case .cols: return "列幅"
        case .rows: return "行幅"
        case .tuning: return "動作"
        case .slots: return "キー"
        case .dict: return "辞書"
        }
    }
}

private enum InlineInputTarget {
    case none
    case customSlotText
    case dictReading
    case dictWord
}

private struct KeyboardHostContainer: View {
    @State var config: KeyboardLayoutConfig
    @ObservedObject var engine: JapaneseConversionEngine
    @State private var selectedCell: (r: Int, c: Int)? = nil
    @State private var isTrackpadMode = false
    @State private var isCandidatesExpanded = false
    @State private var isEditing = false
    @State private var editTab: InlineEditTab = .cols

    // カスタムスロット編集用
    @State private var selectedSlotID: String = "slot1"
    @State private var customSlotDraft: String = ""

    // ユーザー辞書編集用
    @State private var dictReadingDraft: String = ""
    @State private var dictWordDraft: String = ""
    @State private var inlineInputTarget: InlineInputTarget = .none

    var onCharInput: (String) -> Void
    var onSpace: () -> Void
    var onMoveCursor: (Int) -> Void
    var onEnter: () -> Void
    var onBackspace: () -> Void
    var onModifyLast: () -> Void
    var onCustomAction: (CustomKeyAction) -> Void
    var onSelectCandidate: (Candidate) -> Void
    var onSelectPrediction: (PostCompositionPredictionCandidate) -> Void
    var onCommitRaw: () -> Void
    var onHeightChanged: (Double, Bool) -> Void
    var showGlobeKey: Bool
    var onAdvanceKeyboard: () -> Void

    init(
        initialConfig: KeyboardLayoutConfig,
        engine: JapaneseConversionEngine,
        onCharInput: @escaping (String) -> Void,
        onSpace: @escaping () -> Void,
        onMoveCursor: @escaping (Int) -> Void,
        onEnter: @escaping () -> Void,
        onBackspace: @escaping () -> Void,
        onModifyLast: @escaping () -> Void,
        onCustomAction: @escaping (CustomKeyAction) -> Void,
        onSelectCandidate: @escaping (Candidate) -> Void,
        onSelectPrediction: @escaping (PostCompositionPredictionCandidate) -> Void,
        onCommitRaw: @escaping () -> Void,
        onHeightChanged: @escaping (Double, Bool) -> Void,
        showGlobeKey: Bool,
        onAdvanceKeyboard: @escaping () -> Void
    ) {
        _config = State(initialValue: initialConfig)
        self.engine = engine
        self.onCharInput = onCharInput
        self.onSpace = onSpace
        self.onMoveCursor = onMoveCursor
        self.onEnter = onEnter
        self.onBackspace = onBackspace
        self.onModifyLast = onModifyLast
        self.onCustomAction = onCustomAction
        self.onSelectCandidate = onSelectCandidate
        self.onSelectPrediction = onSelectPrediction
        self.onCommitRaw = onCommitRaw
        self.onHeightChanged = onHeightChanged
        self.showGlobeKey = showGlobeKey
        self.onAdvanceKeyboard = onAdvanceKeyboard
    }

    private var isKeyboardInSwapEditMode: Bool {
        isEditing && editTab == .swap && inlineInputTarget == .none
    }

    var body: some View {
        VStack(spacing: 0) {
            if isEditing {
                inlineEditorPanel
            } else {
                CandidateBarView(
                    candidates: engine.candidates,
                    postPredictions: engine.postPredictions,
                    isTrackpadMode: isTrackpadMode,
                    isExpanded: $isCandidatesExpanded,
                    onSelectCandidate: onSelectCandidate,
                    onSelectPrediction: onSelectPrediction
                )
            }

            ZStack {
                KeyboardView(
                    config: $config,
                    isEditing: isKeyboardInSwapEditMode,
                    hasComposingText: engine.hasComposingText,
                    selectedCell: $selectedCell,
                    isTrackpadMode: $isTrackpadMode,
                    onCharInput: { text in
                        handleKeyboardCharInput(text)
                    },
                    onSpace: {
                        handleKeyboardSpace()
                    },
                    onMoveCursor: { offset in
                        if inlineInputTarget == .none {
                            onMoveCursor(offset)
                        }
                    },
                    onEnter: {
                        handleKeyboardEnter()
                    },
                    onBackspace: {
                        handleKeyboardBackspace()
                    },
                    onModifyLast: {
                        handleKeyboardModifyLast()
                    },
                    onCustomAction: { action in
                        handleKeyboardCustomAction(action)
                    },
                    onSwapCol1And5: {
                        config.swapCol1And5()
                        LayoutStore.save(config)
                    },
                    onCellSwap: { r1, c1, r2, c2 in
                        config.swapCells(r1: r1, c1: c1, r2: r2, c2: c2)
                        LayoutStore.save(config)
                    }
                )

                if !isEditing && isCandidatesExpanded {
                    ExpandedCandidateGridView(
                        candidates: engine.candidates,
                        postPredictions: engine.postPredictions,
                        onSelectCandidate: { candidate in
                            isCandidatesExpanded = false
                            onSelectCandidate(candidate)
                        },
                        onSelectPrediction: { pred in
                            isCandidatesExpanded = false
                            onSelectPrediction(pred)
                        }
                    )
                }
            }
            .frame(height: config.height)
            .padding(.horizontal, 6)
            .padding(.top, 6)

            HStack {
                if showGlobeKey {
                    Button(action: onAdvanceKeyboard) {
                        Image(systemName: "globe")
                            .font(.system(size: 18))
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(width: 44, height: 28)
                    }
                }
                Spacer()
                Button {
                    toggleEditing()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isEditing ? "checkmark.circle.fill" : "slider.horizontal.3")
                            .font(.caption)
                        Text(isEditing ? "完了" : "調整")
                            .font(.caption.bold())
                    }
                    .foregroundStyle(isEditing ? Color(red: 0.65, green: 0.82, blue: 1.0) : .white.opacity(0.55))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
            .frame(height: 28)
            .padding(.horizontal, 4)
        }
        .background(Color(white: 0.05))
        .onAppear {
            let latest = LayoutStore.load()
            config = latest
            engine.maxCandidates = latest.maxCandidates
            engine.applyUserDictionary(latest.userDictionary)
            onHeightChanged(latest.height, isEditing)
        }
    }

    // MARK: - Routing input to either host text field or inline editor draft

    private func handleKeyboardCharInput(_ text: String) {
        switch inlineInputTarget {
        case .none:
            onCharInput(text)
        case .dictReading:
            dictReadingDraft.append(text)
        case .dictWord, .customSlotText:
            engine.insertKana(text)
        }
    }

    private func handleKeyboardSpace() {
        switch inlineInputTarget {
        case .none:
            onSpace()
        case .dictReading:
            break
        case .dictWord:
            if let committed = engine.commitFirstCandidateOrRaw() {
                dictWordDraft.append(committed)
            }
        case .customSlotText:
            if let committed = engine.commitFirstCandidateOrRaw() {
                customSlotDraft.append(committed)
            }
        }
    }

    private func handleKeyboardEnter() {
        switch inlineInputTarget {
        case .none:
            onEnter()
        case .dictReading:
            inlineInputTarget = .dictWord
        case .dictWord:
            if let raw = engine.commitRaw() {
                dictWordDraft.append(raw)
            } else {
                registerDictionaryEntry()
            }
        case .customSlotText:
            if let raw = engine.commitRaw() {
                customSlotDraft.append(raw)
            } else {
                applyCustomSlotDraft()
            }
        }
    }

    private func handleKeyboardBackspace() {
        switch inlineInputTarget {
        case .none:
            onBackspace()
        case .dictReading:
            if !dictReadingDraft.isEmpty { dictReadingDraft.removeLast() }
        case .dictWord:
            if !engine.deleteBackward(), !dictWordDraft.isEmpty {
                dictWordDraft.removeLast()
            }
        case .customSlotText:
            if !engine.deleteBackward(), !customSlotDraft.isEmpty {
                customSlotDraft.removeLast()
            }
        }
    }

    private func handleKeyboardModifyLast() {
        switch inlineInputTarget {
        case .none:
            onModifyLast()
        case .dictReading:
            guard let last = dictReadingDraft.last, let next = KeyCatalog.modifierCycle[last] else { return }
            dictReadingDraft.removeLast()
            dictReadingDraft.append(next)
        case .dictWord:
            if engine.modifyLastCharacter() { return }
            guard let last = dictWordDraft.last, let next = KeyCatalog.modifierCycle[last] else { return }
            dictWordDraft.removeLast()
            dictWordDraft.append(next)
        case .customSlotText:
            if engine.modifyLastCharacter() { return }
            guard let last = customSlotDraft.last, let next = KeyCatalog.modifierCycle[last] else { return }
            customSlotDraft.removeLast()
            customSlotDraft.append(next)
        }
    }

    private func handleKeyboardCustomAction(_ action: CustomKeyAction) {
        guard inlineInputTarget == .none else {
            if case .fixedText(let s) = action {
                switch inlineInputTarget {
                case .dictReading: dictReadingDraft.append(s)
                case .dictWord:
                    if let raw = engine.commitRaw() { dictWordDraft.append(raw) }
                    dictWordDraft.append(s)
                case .customSlotText:
                    if let raw = engine.commitRaw() { customSlotDraft.append(raw) }
                    customSlotDraft.append(s)
                case .none: break
                }
            }
            return
        }
        onCustomAction(action)
    }

    private func commitInlineComposingToDraft() {
        guard let raw = engine.commitRaw() else { return }
        switch inlineInputTarget {
        case .dictWord: dictWordDraft.append(raw)
        case .customSlotText: customSlotDraft.append(raw)
        default: break
        }
    }

    private func toggleEditing() {
        if !isEditing {
            onCommitRaw()
            isCandidatesExpanded = false
        } else {
            engine.reset()
            inlineInputTarget = .none
        }
        selectedCell = nil
        isTrackpadMode = false
        isEditing.toggle()
        onHeightChanged(config.height, isEditing)
    }

    private func registerDictionaryEntry() {
        commitInlineComposingToDraft()
        let r = dictReadingDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let w = dictWordDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !r.isEmpty, !w.isEmpty else { return }
        config.userDictionary.insert(UserDictionaryEntry(reading: r, word: w), at: 0)
        LayoutStore.save(config)
        engine.applyUserDictionary(config.userDictionary)
        dictReadingDraft = ""
        dictWordDraft = ""
        inlineInputTarget = .none
    }

    private func applyCustomSlotDraft() {
        commitInlineComposingToDraft()
        let text = customSlotDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        config.slotActions[selectedSlotID] = .fixedText(text)
        LayoutStore.save(config)
        customSlotDraft = ""
        inlineInputTarget = .none
    }

    // MARK: - Inline Editor Panel

    private var inlineEditorPanel: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                ForEach(InlineEditTab.allCases, id: \.self) { tab in
                    Button {
                        commitInlineComposingToDraft()
                        editTab = tab
                        selectedCell = nil
                        inlineInputTarget = .none
                    } label: {
                        Text(tab.title)
                            .font(.caption2.bold())
                            .foregroundStyle(editTab == tab ? .white : .white.opacity(0.55))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                editTab == tab ? Color.accentColor.opacity(0.45) : Color(white: 0.16),
                                in: RoundedRectangle(cornerRadius: 7)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button("完了") {
                    toggleEditing()
                }
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 7))
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)

            // 辞書／任意文字入力中のミニ変換候補バー
            if (inlineInputTarget == .dictWord || inlineInputTarget == .customSlotText), !engine.candidates.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 5) {
                        ForEach(Array(engine.candidates.prefix(15).enumerated()), id: \.offset) { _, candidate in
                            Button {
                                let text = engine.selectCandidate(candidate)
                                if inlineInputTarget == .dictWord {
                                    dictWordDraft.append(text)
                                } else {
                                    customSlotDraft.append(text)
                                }
                            } label: {
                                Text(candidate.text)
                                    .font(.caption)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color(white: 0.22), in: RoundedRectangle(cornerRadius: 6))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .frame(height: 28)
            }

            ScrollView {
                VStack(spacing: 5) {
                    switch editTab {
                    case .swap:
                        swapTabBody
                    case .cols:
                        colsTabBody
                    case .rows:
                        rowsTabBody
                    case .tuning:
                        tuningTabBody
                    case .slots:
                        slotsTabBody
                    case .dict:
                        dictTabBody
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            }
        }
        .frame(height: 164)
        .background(Color(white: 0.09))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(height: 0.5)
        }
    }

    private var swapTabBody: some View {
        VStack(spacing: 6) {
            Text(selectedCell == nil ? "下のキーをタップ→別マスをタップで入替" : "入れ替え先のマスをタップ")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                presetMiniButton("左手") { applyPreset(.leftBasic) }
                presetMiniButton("右手") { applyPreset(.rightBasic) }
                presetMiniButton("均等") { applyPreset(.flat) }
                presetMiniButton("左右反転") {
                    config.mirror()
                    LayoutStore.save(config)
                }
            }
        }
        .padding(.top, 4)
    }

    private var colsTabBody: some View {
        ForEach(config.colWidths.indices, id: \.self) { idx in
            HStack(spacing: 6) {
                Text("列\(idx + 1)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(width: 26, alignment: .leading)
                Slider(value: Binding(
                    get: { config.colWidths[idx] },
                    set: {
                        config.colWidths[idx] = $0
                        LayoutStore.save(config)
                    }
                ), in: 0.4...2.0, step: 0.05)
                Text(String(format: "%.2f", config.colWidths[idx]))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 34, alignment: .trailing)
            }
        }
    }

    private var rowsTabBody: some View {
        ForEach(config.rowHeights.indices, id: \.self) { idx in
            HStack(spacing: 6) {
                Text("行\(idx + 1)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(width: 26, alignment: .leading)
                Slider(value: Binding(
                    get: { config.rowHeights[idx] },
                    set: {
                        config.rowHeights[idx] = $0
                        LayoutStore.save(config)
                    }
                ), in: 0.5...2.0, step: 0.05)
                Text(String(format: "%.2f", config.rowHeights[idx]))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 34, alignment: .trailing)
            }
        }
    }

    private var tuningTabBody: some View {
        VStack(spacing: 4) {
            tuningSliderRow(
                label: "全体の高さ",
                valueText: "\(Int(config.height))pt",
                value: Binding(
                    get: { config.height },
                    set: {
                        config.height = $0
                        LayoutStore.save(config)
                        onHeightChanged($0, isEditing)
                    }
                ),
                range: 180...380,
                step: 2
            )
            tuningSliderRow(
                label: "BS長押し",
                valueText: String(format: "%.2fs", config.bsHoldDelay),
                value: Binding(
                    get: { config.bsHoldDelay },
                    set: {
                        config.bsHoldDelay = $0
                        LayoutStore.save(config)
                    }
                ),
                range: 0.20...1.00,
                step: 0.05
            )
            tuningSliderRow(
                label: "BS連続間隔",
                valueText: String(format: "%.2fs", config.bsRepeatInterval),
                value: Binding(
                    get: { config.bsRepeatInterval },
                    set: {
                        config.bsRepeatInterval = $0
                        LayoutStore.save(config)
                    }
                ),
                range: 0.04...0.25,
                step: 0.01
            )
            tuningSliderRow(
                label: "変換候補数",
                valueText: "\(config.maxCandidates)件",
                value: Binding(
                    get: { Double(config.maxCandidates) },
                    set: {
                        config.maxCandidates = Int($0)
                        engine.maxCandidates = config.maxCandidates
                        LayoutStore.save(config)
                    }
                ),
                range: 10...80,
                step: 5
            )
            tuningSliderRow(
                label: "カーソル幅",
                valueText: String(format: "%.1fpt", config.cursorStepWidth),
                value: Binding(
                    get: { config.cursorStepWidth },
                    set: {
                        config.cursorStepWidth = $0
                        LayoutStore.save(config)
                    }
                ),
                range: 3.0...20.0,
                step: 0.5
            )
            Text("※カーソル幅は小さいほど感度が高く速く動きます（標準7.0pt）")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.45))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func tuningSliderRow(
        label: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 64, alignment: .leading)
            Slider(value: value, in: range, step: step)
            Text(valueText)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.white)
                .frame(width: 44, alignment: .trailing)
        }
    }

    private var slotsTabBody: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach([("slot1", "枠1"), ("slot2", "枠2"), ("slot3", "枠3")], id: \.0) { id, title in
                    let cur = config.slotActions[id]?.displayLabel ?? ""
                    Button {
                        commitInlineComposingToDraft()
                        selectedSlotID = id
                        inlineInputTarget = .none
                    } label: {
                        Text("\(title): \(cur)")
                            .font(.caption2.bold())
                            .foregroundStyle(selectedSlotID == id ? .white : .white.opacity(0.6))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                selectedSlotID == id ? Color.accentColor.opacity(0.45) : Color(white: 0.17),
                                in: RoundedRectangle(cornerRadius: 7)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(CustomKeyAction.presets, id: \.self) { action in
                        let isSelected = config.slotActions[selectedSlotID] == action
                        Button {
                            config.slotActions[selectedSlotID] = action
                            LayoutStore.save(config)
                        } label: {
                            Text(action.shortName)
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    isSelected ? Color.accentColor.opacity(0.55) : Color(white: 0.2),
                                    in: RoundedRectangle(cornerRadius: 6)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 6) {
                Button {
                    commitInlineComposingToDraft()
                    inlineInputTarget = (inlineInputTarget == .customSlotText) ? .none : .customSlotText
                } label: {
                    HStack {
                        let shown = customSlotDraft + (inlineInputTarget == .customSlotText ? engine.composingString : "")
                        Text(shown.isEmpty ? "タップして下のキーで任意文字を入力" : shown)
                            .font(.caption)
                            .foregroundStyle(shown.isEmpty ? .white.opacity(0.45) : .white)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color(white: 0.14), in: RoundedRectangle(cornerRadius: 7))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(inlineInputTarget == .customSlotText ? Color.accentColor : Color.white.opacity(0.1), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Button("設定") {
                    applyCustomSlotDraft()
                }
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.75), in: RoundedRectangle(cornerRadius: 7))
                .buttonStyle(.plain)
            }
        }
    }

    private var dictTabBody: some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                Button {
                    commitInlineComposingToDraft()
                    inlineInputTarget = .dictReading
                } label: {
                    Text(dictReadingDraft.isEmpty ? "読み(かな)" : dictReadingDraft)
                        .font(.caption2)
                        .foregroundStyle(dictReadingDraft.isEmpty ? .white.opacity(0.45) : .white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 6)
                        .background(Color(white: 0.14), in: RoundedRectangle(cornerRadius: 7))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(inlineInputTarget == .dictReading ? Color.accentColor : Color.white.opacity(0.1), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    commitInlineComposingToDraft()
                    inlineInputTarget = .dictWord
                } label: {
                    let shown = dictWordDraft + (inlineInputTarget == .dictWord ? engine.composingString : "")
                    Text(shown.isEmpty ? "登録する単語" : shown)
                        .font(.caption2)
                        .foregroundStyle(shown.isEmpty ? .white.opacity(0.45) : .white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 6)
                        .background(Color(white: 0.14), in: RoundedRectangle(cornerRadius: 7))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(inlineInputTarget == .dictWord ? Color.accentColor : Color.white.opacity(0.1), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)

                Button("登録") {
                    registerDictionaryEntry()
                }
                .font(.caption2.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.8), in: RoundedRectangle(cornerRadius: 7))
                .buttonStyle(.plain)
            }

            if config.userDictionary.isEmpty {
                Text("「読み」と「単語」をそれぞれタップして下のキーで入力→登録")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(config.userDictionary) { entry in
                    HStack {
                        Text("\(entry.reading) → \(entry.word)")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.9))
                            .lineLimit(1)
                        Spacer()
                        Button {
                            config.userDictionary.removeAll { $0.id == entry.id }
                            LayoutStore.save(config)
                            engine.applyUserDictionary(config.userDictionary)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(white: 0.15), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
    }

    private func presetMiniButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption.bold())
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Color(white: 0.2), in: RoundedRectangle(cornerRadius: 7))
            .buttonStyle(.plain)
    }

    private func applyPreset(_ preset: KeyboardLayoutConfig) {
        config = config.applyingPresetGeometry(preset)
        selectedCell = nil
        LayoutStore.save(config)
        onHeightChanged(config.height, isEditing)
    }
}
