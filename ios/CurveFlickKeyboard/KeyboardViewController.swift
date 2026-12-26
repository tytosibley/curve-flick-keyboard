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
        updateHeight(LayoutStore.load().height, isEditing: false)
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

    private func setupKeyboardView() {
        let initialConfig = LayoutStore.load()
        let rootView = KeyboardHostContainer(
            initialConfig: initialConfig,
            engine: engine,
            onCharInput: { [weak self] text, mode in
                guard let self = self else { return }
                if mode == .kana {
                    self.engine.insertKana(text)
                    self.syncMarkedText()
                } else {
                    if let raw = self.engine.commitRaw() {
                        self.textDocumentProxy.insertText(raw)
                    }
                    self.textDocumentProxy.insertText(text)
                }
            },
            onSpace: { [weak self] mode in
                guard let self = self else { return }
                if let committed = self.engine.commitFirstCandidateOrRaw() {
                    self.commitText(committed)
                } else {
                    self.textDocumentProxy.insertText(mode == .kana ? "　" : " ")
                }
            },
            onMoveCursor: { [weak self] offset in
                self?.textDocumentProxy.adjustTextPosition(byCharacterOffset: offset)
            },
            onEnter: { [weak self] in
                guard let self = self else { return }
                if let raw = self.engine.commitRaw() {
                    self.commitText(raw)
                } else {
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
            onSelectCandidate: { [weak self] candidate in
                guard let self = self else { return }
                let committed = self.engine.selectCandidate(candidate)
                self.commitText(committed)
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
        let headerHeight: CGFloat = isEditing ? 142 : 42
        let chromeHeight: CGFloat = 36
        let desired = CGFloat(height) + headerHeight + chromeHeight
        let total = isEditing ? min(desired, 520) : desired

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
    case height

    var title: String {
        switch self {
        case .swap: return "入替"
        case .cols: return "列幅"
        case .rows: return "行幅"
        case .height: return "高さ"
        }
    }
}

private struct KeyboardHostContainer: View {
    @State var config: KeyboardLayoutConfig
    @ObservedObject var engine: JapaneseConversionEngine
    @State private var inputMode: KeyboardInputMode = .kana
    @State private var selectedCell: (r: Int, c: Int)? = nil
    @State private var isTrackpadMode = false
    @State private var isEditing = false
    @State private var editTab: InlineEditTab = .cols

    var onCharInput: (String, KeyboardInputMode) -> Void
    var onSpace: (KeyboardInputMode) -> Void
    var onMoveCursor: (Int) -> Void
    var onEnter: () -> Void
    var onBackspace: () -> Void
    var onModifyLast: () -> Void
    var onSelectCandidate: (Candidate) -> Void
    var onCommitRaw: () -> Void
    var onHeightChanged: (Double, Bool) -> Void
    var showGlobeKey: Bool
    var onAdvanceKeyboard: () -> Void

    init(
        initialConfig: KeyboardLayoutConfig,
        engine: JapaneseConversionEngine,
        onCharInput: @escaping (String, KeyboardInputMode) -> Void,
        onSpace: @escaping (KeyboardInputMode) -> Void,
        onMoveCursor: @escaping (Int) -> Void,
        onEnter: @escaping () -> Void,
        onBackspace: @escaping () -> Void,
        onModifyLast: @escaping () -> Void,
        onSelectCandidate: @escaping (Candidate) -> Void,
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
        self.onSelectCandidate = onSelectCandidate
        self.onCommitRaw = onCommitRaw
        self.onHeightChanged = onHeightChanged
        self.showGlobeKey = showGlobeKey
        self.onAdvanceKeyboard = onAdvanceKeyboard
    }

    var body: some View {
        VStack(spacing: 0) {
            if isEditing {
                inlineEditorPanel
            } else {
                CandidateBarView(
                    composingString: engine.composingString,
                    candidates: engine.candidates,
                    modeLabel: inputMode.label,
                    isTrackpadMode: isTrackpadMode,
                    onCommitRaw: onCommitRaw,
                    onSelectCandidate: onSelectCandidate
                )
            }

            KeyboardView(
                config: $config,
                inputMode: $inputMode,
                isEditing: isEditing,
                hasComposingText: engine.hasComposingText,
                selectedCell: $selectedCell,
                isTrackpadMode: $isTrackpadMode,
                onCharInput: onCharInput,
                onSpace: onSpace,
                onMoveCursor: onMoveCursor,
                onEnter: onEnter,
                onBackspace: onBackspace,
                onModifyLast: onModifyLast,
                onModeChange: { nextMode in
                    if nextMode != .kana {
                        onCommitRaw()
                    }
                    inputMode = nextMode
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
            onHeightChanged(latest.height, isEditing)
        }
    }

    private func toggleEditing() {
        if !isEditing {
            onCommitRaw()
        }
        selectedCell = nil
        isTrackpadMode = false
        isEditing.toggle()
        onHeightChanged(config.height, isEditing)
    }

    private var inlineEditorPanel: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(InlineEditTab.allCases, id: \.self) { tab in
                    Button {
                        editTab = tab
                        selectedCell = nil
                    } label: {
                        Text(tab.title)
                            .font(.caption.bold())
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
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 7))
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)

            ScrollView {
                VStack(spacing: 4) {
                    switch editTab {
                    case .swap:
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
                        .padding(.top, 4)

                    case .cols:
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

                    case .rows:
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

                    case .height:
                        HStack(spacing: 8) {
                            Text("高さ")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.75))
                            Slider(value: Binding(
                                get: { config.height },
                                set: {
                                    config.height = $0
                                    LayoutStore.save(config)
                                    onHeightChanged($0, isEditing)
                                }
                            ), in: 180...380, step: 2)
                            Text("\(Int(config.height))pt")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white)
                                .frame(width: 44, alignment: .trailing)
                        }
                        .padding(.top, 12)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            }
        }
        .frame(height: 142)
        .background(Color(white: 0.09))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(height: 0.5)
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
        config = preset
        selectedCell = nil
        LayoutStore.save(config)
        onHeightChanged(config.height, isEditing)
    }
}
