import SwiftUI
import UIKit

struct ContentView: View {
    @State private var config: KeyboardLayoutConfig = LayoutStore.load()
    @State private var inputMode: KeyboardInputMode = .kana
    @State private var isEditing = true
    @State private var selectedCell: (r: Int, c: Int)? = nil
    @State private var testText = ""
    @State private var toastMessage: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isEditing {
                    editorPanel
                } else {
                    testArea
                }

                Divider()

                VStack(spacing: 4) {
                    KeyboardView(
                        config: $config,
                        inputMode: $inputMode,
                        isEditing: isEditing,
                        selectedCell: $selectedCell,
                        onTextInput: { str in
                            testText.append(str)
                        },
                        onBackspace: {
                            if !testText.isEmpty { testText.removeLast() }
                        },
                        onModifyLast: {
                            guard let last = testText.last,
                                  let next = KeyCatalog.modifierCycle[last] else { return }
                            testText.removeLast()
                            testText.append(next)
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
                        },
                        showGlobeKey: false,
                        onAdvanceKeyboard: {}
                    )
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
                        Text("調整").tag(true)
                        Text("テスト").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 132)
                    .onChange(of: isEditing) { _ in selectedCell = nil }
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
        }
    }

    private var testArea: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("テスト入力（\(inputMode.label)）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("消去") { testText = "" }
                    .font(.caption.bold())
            }
            ScrollView {
                Text(testText.isEmpty ? "下のキーボードで試せます" : testText)
                    .font(.title3)
                    .foregroundStyle(testText.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
                Text("キーをタップ→別マスをタップで入れ替え（🖐で列1と列5を入れ替え）")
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
                        Button("左手標準") { applyPreset(.leftBasic) }
                        Button("右手反転") { applyPreset(.rightBasic) }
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
        config = preset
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
