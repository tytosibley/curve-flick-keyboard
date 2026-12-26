import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

@MainActor
final class JapaneseConversionEngine: ObservableObject {
    @Published private(set) var composingString: String = ""
    @Published private(set) var candidates: [Candidate] = []

    private lazy var converter: KanaKanjiConverter = {
        KanaKanjiConverter.withDefaultDictionary(preloadDictionary: false)
    }()

    private var composingText = ComposingText()

    private lazy var requestOptions: ConvertRequestOptions = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return ConvertRequestOptions(
            N_best: 10,
            requireJapanesePrediction: true,
            requireEnglishPrediction: false,
            keyboardLanguage: .ja_JP,
            learningType: .inputAndOutput,
            maxMemoryCount: 65536,
            memoryDirectoryURL: dir,
            sharedContainerURL: dir,
            textReplacer: .withDefaultEmojiDictionary(),
            specialCandidateProviders: KanaKanjiConverter.defaultSpecialCandidateProviders,
            metadata: .init(versionString: "CurveFlick 0.7.0")
        )
    }()

    var hasComposingText: Bool {
        !composingText.isEmpty
    }

    func insertKana(_ text: String) {
        guard !text.isEmpty else { return }
        composingText.insertAtCursorPosition(text, inputStyle: .direct)
        refreshCandidates()
    }

    /// 未確定文字があれば1文字削除して true を返す
    func deleteBackward() -> Bool {
        guard !composingText.isEmpty else { return false }
        composingText.deleteBackwardFromCursorPosition(count: 1)
        if composingText.isEmpty {
            reset()
        } else {
            refreshCandidates()
        }
        return true
    }

    /// 未確定文字の末尾を濁点・半濁点・小文字へ循環変換できたら true を返す
    func modifyLastCharacter() -> Bool {
        guard !composingText.isEmpty,
              let last = composingText.convertTarget.last,
              let next = KeyCatalog.modifierCycle[last] else {
            return false
        }
        composingText.deleteBackwardFromCursorPosition(count: 1)
        composingText.insertAtCursorPosition(String(next), inputStyle: .direct)
        refreshCandidates()
        return true
    }

    func selectCandidate(_ candidate: Candidate) -> String {
        let committed = candidate.text
        converter.updateLearningData(candidate)
        converter.setCompletedData(candidate)
        converter.commitUpdateLearningData()
        composingText.prefixComplete(composingCount: candidate.composingCount)
        if composingText.isEmpty {
            reset()
        } else {
            refreshCandidates()
        }
        return committed
    }

    func commitLearning() {
        converter.commitUpdateLearningData()
    }

    func commitFirstCandidateOrRaw() -> String? {
        guard !composingText.isEmpty else { return nil }
        if let first = candidates.first {
            return selectCandidate(first)
        }
        return commitRaw()
    }

    func commitRaw() -> String? {
        guard !composingText.isEmpty else { return nil }
        let raw = composingText.convertTarget
        reset()
        return raw
    }

    func reset() {
        composingText.stopComposition()
        converter.stopComposition()
        composingString = ""
        candidates = []
    }

    private func refreshCandidates() {
        let target = composingText.convertTarget
        composingString = target
        guard !target.isEmpty else {
            candidates = []
            return
        }
        let result = converter.requestCandidates(composingText, options: requestOptions)
        candidates = Array(result.mainResults.prefix(20))
    }
}
