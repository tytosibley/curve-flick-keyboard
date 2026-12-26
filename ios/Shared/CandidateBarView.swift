import SwiftUI
import KanaKanjiConverterModuleWithDefaultDictionary

struct CandidateBarView: View {
    let composingString: String
    let candidates: [Candidate]
    let modeLabel: String
    var isTrackpadMode: Bool = false
    var onCommitRaw: () -> Void
    var onSelectCandidate: (Candidate) -> Void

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
            } else if composingString.isEmpty {
                HStack {
                    Text("CurveFlick・\(modeLabel)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.42))
                    Spacer()
                }
                .padding(.horizontal, 12)
            } else {
                HStack(spacing: 6) {
                    Button(action: onCommitRaw) {
                        Text(composingString)
                            .font(.subheadline.bold())
                            .foregroundStyle(Color(red: 0.65, green: 0.82, blue: 1.0))
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.accentColor.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 6) {
                            ForEach(Array(candidates.enumerated()), id: \.offset) { _, candidate in
                                Button {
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
                        .padding(.trailing, 8)
                    }
                }
                .padding(.leading, 8)
            }
        }
        .frame(height: 42)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 0.5)
        }
    }
}
