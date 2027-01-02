import Foundation
import KanaKanjiConverterModuleWithDefaultDictionary

@MainActor
final class JapaneseConversionEngine: ObservableObject {
    @Published private(set) var composingString: String = ""
    @Published private(set) var candidates: [Candidate] = []
    @Published private(set) var postPredictions: [PostCompositionPredictionCandidate] = []

    var maxCandidates: Int = 30

    private lazy var converter: KanaKanjiConverter = {
        KanaKanjiConverter.withDefaultDictionary(preloadDictionary: false)
    }()

    private var composingText = ComposingText()
    private var lastCommittedCandidate: Candidate? = nil

    private var memoryDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    private func makeOptions() -> ConvertRequestOptions {
        let dir = memoryDirectory
        let nBest = min(max(12, maxCandidates / 2), 25)
        return ConvertRequestOptions(
            N_best: nBest,
            requireJapanesePrediction: true,
            requireEnglishPrediction: false,
            keyboardLanguage: .ja_JP,
            learningType: .inputAndOutput,
            maxMemoryCount: 65536,
            memoryDirectoryURL: dir,
            sharedContainerURL: dir,
            textReplacer: .withDefaultEmojiDictionary(),
            specialCandidateProviders: KanaKanjiConverter.defaultSpecialCandidateProviders,
            metadata: .init(versionString: "CurveFlick 0.8.1")
        )
    }

    var hasComposingText: Bool {
        !composingText.isEmpty
    }

    func applyUserDictionary(_ entries: [UserDictionaryEntry]) {
        let elements: [DicdataElement] = entries.compactMap { entry in
            let trimmedReading = entry.reading.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedWord = entry.word.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedReading.isEmpty, !trimmedWord.isEmpty else { return nil }
            let katakanaRuby = trimmedReading.applyingTransform(.hiraganaToKatakana, reverse: false) ?? trimmedReading
            return DicdataElement(
                word: trimmedWord,
                ruby: katakanaRuby,
                cid: CIDData.固有名詞.cid,
                mid: MIDData.一般.mid,
                value: -5
            )
        }
        converter.importDynamicUserDictionary(elements)
        if !composingText.isEmpty {
            refreshCandidates()
        }
    }

    func insertKana(_ text: String) {
        guard !text.isEmpty else { return }
        postPredictions = []
        composingText.insertAtCursorPosition(text, inputStyle: .direct)
        refreshCandidates()
    }

    /// 未確定文字があれば1文字削除して true を返す
    func deleteBackward() -> Bool {
        postPredictions = []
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
        let options = makeOptions()
        converter.updateLearningData(candidate)
        converter.setCompletedData(candidate)
        converter.commitUpdateLearningData()
        composingText.prefixComplete(composingCount: candidate.composingCount)

        if composingText.isEmpty {
            composingText.stopComposition()
            composingString = ""
            candidates = []
            lastCommittedCandidate = candidate
            let preds = converter.requestPostCompositionPredictionCandidates(
                leftSideCandidate: candidate,
                options: options
            )
            postPredictions = Array(preds.prefix(maxCandidates))
        } else {
            postPredictions = []
            refreshCandidates()
        }
        return committed
    }

    func selectPostPrediction(_ prediction: PostCompositionPredictionCandidate) -> String {
        let text = prediction.text
        if let prev = lastCommittedCandidate {
            converter.updateLearningData(prev, with: prediction)
            converter.commitUpdateLearningData()
        }
        postPredictions = []
        converter.stopComposition()
        return text
    }

    func clearPostPredictions() {
        postPredictions = []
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
        postPredictions = []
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
        postPredictions = []
    }

    private func refreshCandidates() {
        let target = composingText.convertTarget
        composingString = target
        guard !target.isEmpty else {
            candidates = []
            return
        }
        let result = converter.requestCandidates(composingText, options: makeOptions())
        var seen = Set<String>()
        var unique: [Candidate] = []
        for item in result.mainResults where !item.text.isEmpty {
            if seen.insert(item.text).inserted {
                unique.append(item)
                if unique.count >= maxCandidates { break }
            }
        }
        candidates = unique
    }
}
