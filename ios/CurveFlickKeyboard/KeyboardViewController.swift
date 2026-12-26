import UIKit
import SwiftUI

@objc(KeyboardViewController)
final class KeyboardViewController: UIInputViewController {
    private var heightConstraint: NSLayoutConstraint?
    private var hostingController: UIHostingController<KeyboardHostContainer>?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.05, alpha: 1.0)
        setupKeyboardView()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateHeight(LayoutStore.load().height)
    }

    private func setupKeyboardView() {
        let initialConfig = LayoutStore.load()
        let rootView = KeyboardHostContainer(
            initialConfig: initialConfig,
            onTextInput: { [weak self] text in
                self?.textDocumentProxy.insertText(text)
            },
            onBackspace: { [weak self] in
                self?.textDocumentProxy.deleteBackward()
            },
            onModifyLast: { [weak self] in
                guard let self = self,
                      let context = self.textDocumentProxy.documentContextBeforeInput,
                      let last = context.last,
                      let next = KeyCatalog.modifierCycle[last] else { return }
                self.textDocumentProxy.deleteBackward()
                self.textDocumentProxy.insertText(String(next))
            },
            onHeightChanged: { [weak self] height in
                self?.updateHeight(height)
            },
            showGlobeKey: needsInputModeSwitchKey,
            onAdvanceKeyboard: { [weak self] in
                self?.advanceToNextInputMode()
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
        let total = CGFloat(height) + 34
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
    @State private var inputMode: KeyboardInputMode = .kana
    @State private var selectedCell: (r: Int, c: Int)? = nil

    var onTextInput: (String) -> Void
    var onBackspace: () -> Void
    var onModifyLast: () -> Void
    var onHeightChanged: (Double) -> Void
    var showGlobeKey: Bool
    var onAdvanceKeyboard: () -> Void

    init(
        initialConfig: KeyboardLayoutConfig,
        onTextInput: @escaping (String) -> Void,
        onBackspace: @escaping () -> Void,
        onModifyLast: @escaping () -> Void,
        onHeightChanged: @escaping (Double) -> Void,
        showGlobeKey: Bool,
        onAdvanceKeyboard: @escaping () -> Void
    ) {
        _config = State(initialValue: initialConfig)
        self.onTextInput = onTextInput
        self.onBackspace = onBackspace
        self.onModifyLast = onModifyLast
        self.onHeightChanged = onHeightChanged
        self.showGlobeKey = showGlobeKey
        self.onAdvanceKeyboard = onAdvanceKeyboard
    }

    var body: some View {
        VStack(spacing: 0) {
            KeyboardView(
                config: $config,
                inputMode: $inputMode,
                isEditing: false,
                selectedCell: $selectedCell,
                onTextInput: onTextInput,
                onBackspace: onBackspace,
                onModifyLast: onModifyLast,
                onSwapCol1And5: {
                    config.swapCol1And5()
                    LayoutStore.save(config)
                },
                onCellSwap: { _, _, _, _ in },
                showGlobeKey: showGlobeKey,
                onAdvanceKeyboard: onAdvanceKeyboard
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
