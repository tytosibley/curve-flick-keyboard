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
        updateHeight(LayoutStore.load().height)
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
            onHeightChanged: { [weak self] height in
                self?.updateHeight(height)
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
        updateHeight(initialConfig.height)
    }

    private func updateHeight(_ height: Double) {
        // 候補バー(42) + キーボード高さ + 上下余白とフッター(36)
        let total = CGFloat(height) + 78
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

private struct KeyboardHostContainer: View {
    @State var config: KeyboardLayoutConfig
    @ObservedObject var engine: JapaneseConversionEngine
    @State private var inputMode: KeyboardInputMode = .kana
    @State private var selectedCell: (r: Int, c: Int)? = nil
    @State private var isTrackpadMode = false

    var onCharInput: (String, KeyboardInputMode) -> Void
    var onSpace: (KeyboardInputMode) -> Void
    var onMoveCursor: (Int) -> Void
    var onEnter: () -> Void
    var onBackspace: () -> Void
    var onModifyLast: () -> Void
    var onSelectCandidate: (Candidate) -> Void
    var onCommitRaw: () -> Void
    var onHeightChanged: (Double) -> Void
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
        onHeightChanged: @escaping (Double) -> Void,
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
            CandidateBarView(
                composingString: engine.composingString,
                candidates: engine.candidates,
                modeLabel: inputMode.label,
                isTrackpadMode: isTrackpadMode,
                onCommitRaw: onCommitRaw,
                onSelectCandidate: onSelectCandidate
            )

            KeyboardView(
                config: $config,
                inputMode: $inputMode,
                isEditing: false,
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
                onCellSwap: { _, _, _, _ in }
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
                Text("CurveFlick \(inputMode.label)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.35))
                    .padding(.trailing, 8)
            }
            .frame(height: 28)
            .padding(.horizontal, 4)
        }
        .background(Color(white: 0.05))
        .onAppear {
            let latest = LayoutStore.load()
            config = latest
            onHeightChanged(latest.height)
        }
    }
}
