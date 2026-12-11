import LiveSession
import RulesContent
import SwiftUI

/// The live transcript along the bottom of the main screen. It never freezes, even when the feed is held.
/// It follows the newest text until the user scrolls back, and returns when they jump back or the feed resumes.
/// Long-pressing a finalized word selects it, to save as a correction.
struct TranscriptStripView: View {
    let session: SessionModel
    /// Opens the correction picker for the selected phrase.
    let onTreatAs: (String) -> Void
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 24
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var following = true
    @State private var atBottom = true
    @State private var wordFrames = WordFrames()

    private nonisolated static let flowSpace = "transcriptFlow"

    var body: some View {
        VStack(spacing: 4) {
            handle
            if session.stripSelection != nil {
                selectionBar
            }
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
            if !frozen, session.stripSelection == nil { jumpToLatest() }
        }
        .onChange(of: session.stripSelection == nil) { _, ended in
            if ended { jumpToLatest() }
        }
    }

    private var transcript: some View {
        let words = session.stripWords
        let caretID = words.last?.isInProgress == true ? words.last?.id : nil
        let selection = session.stripSelection
        return ScrollView(.vertical) {
            TranscriptFlow(lineHeight: lineHeight) {
                ForEach(words) { word in
                    StripWordView(
                        word: word,
                        showsCaret: word.id == caretID,
                        isSelected: word.source.map { selection?.contains($0) == true } ?? false,
                        isSelecting: selection != nil,
                        onTap: { tap(word) },
                        onLongPress: { beginSelection(at: word) }
                    )
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.flowSpace)) } action: { frame in
                        if let source = word.source { wordFrames.bySource[source] = frame }
                    }
                }
                if let message = session.statusMessage {
                    Text(message)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("transcriptStatus")
                }
            }
            .overlay(alignment: .topLeading) { selectionHandles }
            .coordinateSpace(.named(Self.flowSpace))
        }
        .scrollDisabled(selection != nil)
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
        .onScrollGeometryChange(for: CGRect.self) { $0.visibleRect } action: { _, visible in
            wordFrames.visible = visible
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
        .onChange(of: words.first?.source?.lineID) { _, firstLineID in
            wordFrames.bySource = wordFrames.bySource.filter { $0.key.lineID >= firstLineID ?? .max }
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

    // MARK: Selection

    private func tap(_ word: StripWord) {
        if session.stripSelection != nil {
            session.tapWhileSelecting(word)
        } else if let keys = word.highlightKeys {
            session.selectHighlight(keys)
        }
    }

    private func beginSelection(at word: StripWord) {
        guard word.source != nil else { return }
        following = false
        session.beginSelection(at: word)
    }

    private var selectionBar: some View {
        HStack(spacing: 12) {
            Text("“\(session.selectedText ?? "")”")
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityIdentifier("selectedPhrase")
            Spacer()
            Button("Treat as…") {
                if let text = session.selectedText { onTreatAs(text) }
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.gold)
            .accessibilityIdentifier("treatAsButton")
            Button("Cancel") { session.cancelSelection() }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("cancelSelectionButton")
        }
        .font(.callout)
    }

    @ViewBuilder private var selectionHandles: some View {
        if let selection = session.stripSelection,
           let first = wordFrames.bySource[selection.first],
           let last = wordFrames.bySource[selection.last] {
            ZStack(alignment: .topLeading) {
                SelectionHandle()
                    .position(x: first.minX - 2, y: first.midY)
                    .gesture(handleDrag { session.moveSelectionStart(to: $0) })
                SelectionHandle()
                    .position(x: last.maxX + 2, y: last.midY)
                    .gesture(handleDrag { session.moveSelectionEnd(to: $0) })
            }
            .accessibilityHidden(true)
        }
    }

    private func handleDrag(_ move: @escaping (StripWord) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.flowSpace)).onChanged { value in
            session.touch()
            guard let source = HandleDrag.target(for: value.location, frames: wordFrames.bySource, visible: wordFrames.visible),
                  let word = session.stripWords.first(where: { $0.source == source }) else { return }
            move(word)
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

/// Finalized words' frames in the flow's coordinate space, for placing and dragging the selection handles,
/// and the part of the flow scrolled into view. A plain class, so recording a frame doesn't redraw the strip.
private final class WordFrames {
    var bySource: [StripWord.Source: CGRect] = [:]
    var visible: CGRect = .zero
}

/// Where a dragged selection handle lands.
enum HandleDrag {
    /// The visible word nearest the point, preferring words on the point's row. The flow lays out every kept line,
    /// so words scrolled out of view have frames too; they're skipped, or a handle could land where it can't be seen.
    /// Without a visible area yet, every word counts.
    static func target(for point: CGPoint, frames: [StripWord.Source: CGRect], visible: CGRect) -> StripWord.Source? {
        let shown = frames.filter { visible.minY...visible.maxY ~= $0.value.midY }
        let words = shown.isEmpty ? frames : shown
        let onRow = words.filter { $0.value.minY...$0.value.maxY ~= point.y }
        let candidates = onRow.isEmpty ? words : onRow
        return candidates.min { lhs, rhs in
            (distance(point, lhs.value), lhs.key) < (distance(point, rhs.value), rhs.key)
        }?.key
    }

    private static func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return dx * dx + dy * dy
    }
}

/// A selection end in the strip, like the system's text selection handles.
private struct SelectionHandle: View {
    var body: some View {
        Capsule()
            .fill(Theme.gold)
            .frame(width: 3, height: 26)
            .overlay(alignment: .top) {
                Circle().fill(Theme.gold).frame(width: 10, height: 10).offset(y: -5)
            }
            .frame(width: 32, height: 40)
            .contentShape(Rectangle())
    }
}

extension StripWord {
    /// The terms a tap on this word opens, if it's highlighted.
    var highlightKeys: Set<TermKey>? {
        runs.first(where: { !$0.keys.isEmpty })?.keys
    }
}

struct StripWordView: View {
    let word: StripWord
    var showsCaret = false
    var isSelected = false
    var isSelecting = false
    let onTap: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        let isButton = isSelecting ? word.source != nil : word.highlightKeys != nil
        Text(Self.attributed(word, caret: showsCaret))
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.gold.opacity(0.35))
                        .padding(.horizontal, -2.5)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .onLongPressGesture(minimumDuration: 0.4, perform: onLongPress)
            .accessibilityLabel(word.text)
            .accessibilityRemoveTraits(isButton ? [] : .isButton)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityAction(.default, onTap)
            .accessibilityActions {
                if word.source != nil, !isSelecting {
                    Button("Select for a correction", action: onLongPress)
                }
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
