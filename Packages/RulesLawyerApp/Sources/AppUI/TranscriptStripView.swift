import LiveSession
import RulesContent
import SwiftUI

/// The live transcript along the bottom of the main screen. It never freezes, even when the feed is held.
struct TranscriptStripView: View {
    let session: SessionModel
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 24

    var body: some View {
        VStack(spacing: 4) {
            handle
            HStack(alignment: .bottom, spacing: 12) {
                BottomAnchoredFlow(maxLines: collapsed ? 1 : 3, lineHeight: lineHeight) {
                    let words = session.stripWords
                    let caretID = words.last?.runs.first?.style == .volatile ? words.last?.id : nil
                    ForEach(words) { word in
                        StripWordView(word: word, showsCaret: word.id == caretID) { session.selectHighlight($0) }
                    }
                    if let message = session.statusMessage {
                        Text(message)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("transcriptStatus")
                    }
                }
                .clipped()
                .mask(fade)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("transcriptStrip")

                Text(session.engineKind.displayName)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .accessibilityIdentifier("engineLabel")
            }
        }
        .font(.body)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        .background(.black.opacity(0.35))
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(0.18)).frame(height: 1)
        }
    }

    private var handle: some View {
        Capsule()
            .fill(.secondary.opacity(0.5))
            .frame(width: 36, height: 5)
            .padding(.top, 6)
            .frame(maxWidth: .infinity, minHeight: 20)
            .contentShape(Rectangle())
            .onTapGesture { collapsed.toggle() }
            .gesture(DragGesture(minimumDistance: 10).onEnded { value in
                if value.translation.height > 0 { collapsed = true }
                if value.translation.height < 0 { collapsed = false }
            })
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(collapsed ? "Expand live transcript" : "Collapse live transcript")
    }

    private var fade: LinearGradient {
        let top: Color = collapsed ? .black : .black.opacity(0.25)
        return LinearGradient(colors: [top, .black, .black], startPoint: .top, endPoint: .bottom)
    }
}

struct StripWordView: View {
    let word: StripWord
    var showsCaret = false
    let onTap: (Set<TermKey>) -> Void

    var body: some View {
        let label = Text(Self.attributed(word, caret: showsCaret))
        if let keys = word.runs.first(where: { !$0.keys.isEmpty })?.keys {
            Button { onTap(keys) } label: { label }
                .buttonStyle(.plain)
                .accessibilityLabel(word.text)
        } else {
            label
        }
    }

    static func attributed(_ word: StripWord, caret: Bool) -> AttributedString {
        var text = word.runs.reduce(into: AttributedString()) { result, run in
            var piece = AttributedString(run.text)
            switch run.style {
            case .plain:
                piece.foregroundColor = .primary.opacity(0.85)
            case .card(let category):
                piece.foregroundColor = .white
                piece.font = .body.weight(.semibold)
                piece.underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.color(for: category))
            case .chip:
                piece.foregroundColor = .primary.opacity(0.85)
                piece.underlineStyle = Text.LineStyle(pattern: .dash, color: .gray)
            case .wake:
                piece.foregroundColor = Theme.gold
                piece.font = .body.bold()
            case .asked:
                piece.foregroundColor = .white
                piece.underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.gold)
                piece.backgroundColor = Theme.gold.opacity(0.18)
            case .volatile:
                piece.foregroundColor = .secondary
                piece.font = .body.italic()
            }
            result += piece
        }
        if caret {
            var mark = AttributedString("▍")
            mark.foregroundColor = .secondary
            text += mark
        }
        return text
    }
}
