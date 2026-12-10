import LiveSession
import RulesContent
import SwiftUI

/// The live transcript along the bottom of the main screen. It never freezes, even when the feed is held.
/// It follows the newest text until the user scrolls back, and returns when they jump back or the feed resumes.
struct TranscriptStripView: View {
    let session: SessionModel
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 24
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var following = true
    @State private var atBottom = true

    var body: some View {
        VStack(spacing: 4) {
            handle
            HStack(alignment: .bottom, spacing: 12) {
                transcript
                if !following {
                    Button("Jump to latest", systemImage: "arrow.down.to.line") { jumpToLatest() }
                        .font(.caption)
                        .buttonStyle(.bordered)
                        .tint(Theme.gold)
                        .accessibilityIdentifier("jumpToLatestButton")
                }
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
        .onChange(of: session.feed.isFrozen) { _, frozen in
            if !frozen { jumpToLatest() }
        }
    }

    private var transcript: some View {
        let words = session.stripWords
        let caretID = words.last?.isInProgress == true ? words.last?.id : nil
        return ScrollView(.vertical) {
            TranscriptFlow(lineHeight: lineHeight) {
                ForEach(words) { word in
                    StripWordView(word: word, showsCaret: word.id == caretID) { session.selectHighlight($0) }
                }
                if let message = session.statusMessage {
                    Text(message)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("transcriptStatus")
                }
            }
        }
        .frame(height: CGFloat(collapsed ? 1 : 3) * lineHeight)
        .scrollPosition($position)
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        .defaultScrollAnchor(.bottom, for: .alignment)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxY >= geometry.contentSize.height - 2
        } action: { _, isAtBottom in
            atBottom = isAtBottom
        }
        .onScrollPhaseChange { _, phase in
            switch phase {
            case .interacting:
                following = false
                session.touch()
            case .idle:
                following = atBottom
            default:
                break
            }
        }
        .onChange(of: words.last?.id) {
            if following { position.scrollTo(edge: .bottom) }
        }
        .onChange(of: collapsed) {
            if following { position.scrollTo(edge: .bottom) }
        }
        .mask(fade)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transcriptStrip")
    }

    private func jumpToLatest() {
        following = true
        position.scrollTo(edge: .bottom)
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
