import SwiftUI
import KanaKanjiConverterModuleWithDefaultDictionary

struct CandidateBarView: View {
    let candidates: [Candidate]
    let postPredictions: [PostCompositionPredictionCandidate]
    var isTrackpadMode: Bool = false
    @Binding var isExpanded: Bool
    var onSelectCandidate: (Candidate) -> Void
    var onSelectPrediction: (PostCompositionPredictionCandidate) -> Void

    private var hasAnyItem: Bool {
        !candidates.isEmpty || !postPredictions.isEmpty
    }

    var body: some View {
        ZStack {
            Color(white: 0.09)

            if isTrackpadMode {
                HStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "arrow.left.and.right")
                        .font(.caption.bold())
                    Text("カーソル移動中")
                        .font(.caption.bold())
                    Spacer()
                }
                .foregroundStyle(Color(red: 0.65, green: 0.82, blue: 1.0))
            } else if !candidates.isEmpty {
                HStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 6) {
                            ForEach(Array(candidates.enumerated()), id: \.offset) { _, candidate in
                                Button {
                                    isExpanded = false
                                    onSelectCandidate(candidate)
                                } label: {
                                    Text(candidate.text)
                                        .font(.body)
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color(white: 0.19), in: RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 8)
                    }

                    expandToggleButton
                }
            } else if !postPredictions.isEmpty {
                HStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 6) {
                            ForEach(Array(postPredictions.enumerated()), id: \.offset) { _, pred in
                                Button {
                                    isExpanded = false
                                    onSelectPrediction(pred)
                                } label: {
                                    Text(pred.text)
                                        .font(.body)
                                        .foregroundStyle(Color(red: 0.82, green: 0.90, blue: 1.0))
                                        .lineLimit(1)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(Color.accentColor.opacity(0.35), lineWidth: 0.8)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 8)
                    }

                    expandToggleButton
                }
            } else {
                HStack {
                    Text("CurveFlick")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.35))
                    Spacer()
                }
                .padding(.horizontal, 12)
            }
        }
        .frame(height: 42)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 0.5)
        }
        .onChange(of: hasAnyItem) { hasItem in
            if !hasItem { isExpanded = false }
        }
    }

    private var expandToggleButton: some View {
        Button {
            isExpanded.toggle()
        } label: {
            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 36, height: 42)
                .background(Color(white: 0.12))
        }
        .buttonStyle(.plain)
    }
}

struct ExpandedCandidateGridView: View {
    let candidates: [Candidate]
    let postPredictions: [PostCompositionPredictionCandidate]
    var onSelectCandidate: (Candidate) -> Void
    var onSelectPrediction: (PostCompositionPredictionCandidate) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 68), spacing: 6)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 6) {
                if !candidates.isEmpty {
                    ForEach(Array(candidates.enumerated()), id: \.offset) { _, candidate in
                        Button {
                            onSelectCandidate(candidate)
                        } label: {
                            Text(candidate.text)
                                .font(.body)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 9)
                                .background(Color(white: 0.19), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    ForEach(Array(postPredictions.enumerated()), id: \.offset) { _, pred in
                        Button {
                            onSelectPrediction(pred)
                        } label: {
                            Text(pred.text)
                                .font(.body)
                                .foregroundStyle(Color(red: 0.82, green: 0.90, blue: 1.0))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 9)
                                .background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(8)
        }
        .background(Color(white: 0.06))
    }
}
