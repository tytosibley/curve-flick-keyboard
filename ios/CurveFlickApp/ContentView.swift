import SwiftUI
import UIKit

struct ContentView: View {
    @State private var config: KeyboardLayoutConfig = LayoutStore.load()
    @State private var isEditing = false
    @State private var selectedCell: (r: Int, c: Int)? = nil
    @State private var isTrackpadMode = false
    @State private var isCandidatesExpanded = false
    @State private var testText = ""
    @State private var toastMessage: String? = nil
    @StateObject private var engine = JapaneseConversionEngine()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isEditing {
                    editorPanel
                } else {
                    testArea
                }

                Divider()

                VStack(spacing: 0) {
                    if !isEditing {
                        CandidateBarView(
                            candidates: engine.candidates,
                            postPredictions: engine.postPredictions,
                            isTrackpadMode: isTrackpadMode,
                            isExpanded: $isCandidatesExpanded,
                            onSelectCandidate: { candidate in
                                let committed = engine.selectCandidate(candidate)
                                testText.append(committed)
                            },
                            onSelectPrediction: { pred in
                                let text = engine.selectPostPrediction(pred)
                                testText.append(text)
                            }
                        )
                    }

                    ZStack {
                        KeyboardView(
                            config: $config,
                            isEditing: isEditing,
                            hasComposingText: engine.hasComposingText,
                            selectedCell: $selectedCell,
                            isTrackpadMode: $isTrackpadMode,
                            onCharInput: { str in
                                engine.insertKana(str)
                            },
                            onSpace: {
                                if let committed = engine.commitFirstCandidateOrRaw() {
                                    testText.append(committed)
                                } else {
                                    engine.clearPostPredictions()
                                    testText.append("　")
                                }
                            },
                            onMoveCursor: { _ in },
                            onEnter: {
                                if let raw = engine.commitRaw() {
                                    testText.append(raw)
                                } else {
                                    engine.clearPostPredictions()
                                    testText.append("\n")
                                }
                            },
                            onBackspace: {
                                if !engine.deleteBackward(), !testText.isEmpty {
                                    testText.removeLast()
                                }
                            },
                            onModifyLast: {
                                if engine.modifyLastCharacter() { return }
                                guard let last = testText.last,
                                      let next = KeyCatalog.modifierCycle[last] else { return }
                                testText.removeLast()
                                testText.append(next)
                            },
                            onCustomAction: { action in
                                handleTestCustomAction(action)
                            },
                            onSwapCol1And5: {
                                config.swapCol1And5()
                                saveConfig()
                                showToast("列1と列5を入れ替えました")
                            },
                            onCellSwap: { r1, c1, r2, c2 in
                                config.swapCells(r1: r1, c1: c1, r2: r2, c2: c2)
                                saveConfig()
                                showToast("キーを入れ替えました")
                            }
                        )

                        if !isEditing && isCandidatesExpanded {
                            ExpandedCandidateGridView(
                                candidates: engine.candidates,
                                postPredictions: engine.postPredictions,
                                onSelectCandidate: { candidate in
                                    isCandidatesExpanded = false
                                    let committed = engine.selectCandidate(candidate)
                                    testText.append(committed)
                                },
                                onSelectPrediction: { pred in
                                    isCandidatesExpanded = false
                                    let text = engine.selectPostPrediction(pred)
                                    testText.append(text)
                                }
                            )
                        }
                    }
                    .frame(height: config.height)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                }
                .background(Color(white: 0.05))
            }
            .background(Color.black)
            .navigationTitle("CurveFlick")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Picker("モード", selection: $isEditing) {
                        Text("テスト").tag(false)
                        Text("調整").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 132)
                    .onChange(of: isEditing) { _ in
                        selectedCell = nil
                        isCandidatesExpanded = false
                        if isEditing, let raw = engine.commitRaw() {
                            testText.append(raw)
                        }
                    }
                }
            }
            .overlay(alignment: .top) {
                if let msg = toastMessage {
                    Text(msg)
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.top, 8)
                        .transition(.opacity)
                }
            }
            .onAppear {
                engine.maxCandidates = config.maxCandidates
                engine.applyUserDictionary(config.userDictionary)
            }
        }
    }

    private func handleTestCustomAction(_ action: CustomKeyAction) {
        if let raw = engine.commitRaw() { testText.append(raw) }
        switch action {
        case .parenPair: testText.append("()")
        case .bracketPair: testText.append("「」")
        case .doubleBracketPair: testText.append("『』")
        case .squareBracketPair: testText.append("【】")
        case .newline: testText.append("\n")
        case .fixedText(let s): testText.append(s)
        case .cursorLeft, .cursorRight, .empty: break
        }
    }

    private var testArea: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("テスト入力（かな専用・変換＆予測対応）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("消去") {
                    engine.reset()
                    testText = ""
                }
                .font(.caption.bold())
            }
            ScrollView {
                if testText.isEmpty && engine.composingString.isEmpty {
                    Text("下のキーボードで試せます（設定調整はメモアプリ等のキーボード右下「調整」からも可能）")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    (Text(testText) + Text(engine.composingString).underline().foregroundColor(.accentColor))
                        .font(.title3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(10)
            .background(Color(white: 0.1), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(12)
        .frame(maxHeight: .infinity)
    }

    private var editorPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("※サイドロード環境ではメモアプリ側のキーボード右下「調整」ボタンから調整してください。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 6) {
                    Text("全体の高さ: \(Int(config.height))pt")
                        .font(.caption.bold())
                    Slider(value: $config.height, in: 180...380, step: 2)
                        .onChange(of: config.height) { _ in saveConfig() }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("列の幅")
                        .font(.caption.bold())
                    ForEach(config.colWidths.indices, id: \.self) { idx in
                        HStack {
                            Text("列\(idx + 1)")
                                .font(.caption)
                                .frame(width: 34, alignment: .leading)
                            Slider(value: Binding(
                                get: { config.colWidths[idx] },
                                set: { config.colWidths[idx] = $0; saveConfig() }
                            ), in: 0.4...2.0, step: 0.05)
                            Text(String(format: "%.2f", config.colWidths[idx]))
                                .font(.caption.monospacedDigit())
                                .frame(width: 38, alignment: .trailing)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("行の幅")
                        .font(.caption.bold())
                    ForEach(config.rowHeights.indices, id: \.self) { idx in
                        HStack {
                            Text("行\(idx + 1)")
                                .font(.caption)
                                .frame(width: 34, alignment: .leading)
                            Slider(value: Binding(
                                get: { config.rowHeights[idx] },
                                set: { config.rowHeights[idx] = $0; saveConfig() }
                            ), in: 0.5...2.0, step: 0.05)
                            Text(String(format: "%.2f", config.rowHeights[idx]))
                                .font(.caption.monospacedDigit())
                                .frame(width: 38, alignment: .trailing)
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button("左手カスタム") { applyPreset(.leftBasic) }
                        Button("右手入替") { applyPreset(.rightBasic) }
                        Button("均等") { applyPreset(.flat) }
                        Button("左右反転") {
                            config.mirror()
                            saveConfig()
                            showToast("左右反転しました")
                        }
                        Button("JSONコピー") {
                            if let json = LayoutStore.toJSONString(config) {
                                UIPasteboard.general.string = json
                                showToast("JSONをコピーしました")
                            }
                        }
                        Button("JSON貼付") {
                            if let str = UIPasteboard.general.string,
                               let imported = LayoutStore.fromJSONString(str) {
                                config = imported
                                engine.maxCandidates = imported.maxCandidates
                                engine.applyUserDictionary(imported.userDictionary)
                                saveConfig()
                                showToast("JSONを読み込みました")
                            } else {
                                showToast("JSONが読み取れませんでした")
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .font(.caption.bold())
                }
            }
            .padding(12)
        }
        .frame(maxHeight: .infinity)
    }

    private func applyPreset(_ preset: KeyboardLayoutConfig) {
        config = config.applyingPresetGeometry(preset)
        selectedCell = nil
        saveConfig()
        showToast("\(preset.name ?? "プリセット")を読み込みました")
    }

    private func saveConfig() {
        LayoutStore.save(config)
    }

    private func showToast(_ msg: String) {
        withAnimation { toastMessage = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if toastMessage == msg {
                withAnimation { toastMessage = nil }
            }
        }
    }
}
