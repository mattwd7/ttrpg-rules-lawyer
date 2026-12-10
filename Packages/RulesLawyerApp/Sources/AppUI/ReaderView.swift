import Feed
import LiveSession
import RulesContent
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The right pane: the selected item, or a full explanation when listening can't work.
struct ReaderView: View {
    let session: SessionModel

    var body: some View {
        Group {
            if let problem = session.problem {
                ProblemView(session: session, problem: problem)
            } else {
                switch session.feed.selection {
                case .terms(let keys)?:
                    ItemReader(session: session, item: .terms(keys), entries: session.library.readerEntries(for: keys))
                case .notFound(let query)?:
                    ContentUnavailableView("Couldn't find “\(query)”", systemImage: "questionmark.circle", description: Text("No entry in your packs matches what was asked."))
                case nil:
                    NothingOpenView()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("reader")
    }
}

private struct NothingOpenView: View {
    var body: some View {
        ContentUnavailableView("Nothing open", systemImage: "book", description: Text("The newest term you mention opens here. Tap any item to read it."))
    }
}

/// One feed item. An ambiguous item shows its first term and links to the others. A term in several packs
/// shows the highest-priority pack's version, with a switcher for the rest.
private struct ItemReader: View {
    let session: SessionModel
    let item: FeedItemKey
    let entries: [Entry]
    @State private var chosen: TermKey?
    @State private var chosenPack: String?

    var body: some View {
        let entry = entries.first { $0.termKey == chosen } ?? entries.first
        if let entry {
            let sources = session.library.sources(for: entry.termKey)
            let shown = sources.first { $0.packID == chosenPack } ?? sources.first
            ScrollView {
                EntryReader(
                    session: session,
                    item: item,
                    entry: shown?.entry ?? entry,
                    others: entries.filter { $0.termKey != entry.termKey },
                    sources: sources,
                    shownPack: Binding(get: { shown?.packID ?? "" }, set: { chosenPack = $0 })
                ) {
                    chosen = $0
                    chosenPack = nil
                }
                .padding(28)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(entry.termKey)
            .onChange(of: item) {
                chosen = nil
                chosenPack = nil
            }
        } else {
            NothingOpenView()
        }
    }
}

private struct EntryReader: View {
    let session: SessionModel
    let item: FeedItemKey
    let entry: Entry
    let others: [Entry]
    let sources: [SourcedEntry]
    @Binding var shownPack: String
    let choose: (TermKey) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    CategoryTag(category: entry.category)
                    if let subtitle = entry.subtitle, subtitle != entry.category.displayName {
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Text(entry.name).font(.largeTitle.bold())
            }

            HStack(spacing: 12) {
                let pinned = session.isPinned(item)
                Button(pinned ? "Unpin" : "Pin", systemImage: pinned ? "pin.slash" : "pin") {
                    pinned ? session.unpin(item) : session.pin(item)
                }
                .accessibilityIdentifier("readerPinButton")
                let muted = session.isMuted(entry.termKey)
                Button(muted ? "Unmute" : "Mute", systemImage: muted ? "speaker.wave.2" : "speaker.slash") {
                    muted ? session.unmute([entry.termKey]) : session.mute([entry.termKey])
                }
                .accessibilityIdentifier("readerMuteButton")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            if !others.isEmpty {
                HStack(spacing: 8) {
                    Text("Also heard as").foregroundStyle(.secondary)
                    ForEach(others) { other in
                        Button(other.labelWithCategory) { choose(other.termKey) }
                    }
                }
                .font(.subheadline)
            }

            if sources.count > 1 {
                Picker("Pack", selection: $shownPack) {
                    ForEach(sources) { source in
                        Text(source.packName).tag(source.packID)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 420)
                .accessibilityIdentifier("packSwitcher")
            }

            if !entry.facts.isEmpty {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                    ForEach(Array(entry.facts.enumerated()), id: \.offset) { _, fact in
                        GridRow {
                            Text(fact.label).foregroundStyle(.secondary)
                            Text(fact.value).fontWeight(.semibold)
                        }
                    }
                }
                .font(.title3)
            }

            MarkdownView(entry.body)
                .font(.title3)

            if let source = entry.source {
                Text(source).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

private struct ProblemView: View {
    let session: SessionModel
    let problem: ListeningProblem
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: problem == .microphoneDenied ? "mic.slash" : "icloud.and.arrow.down")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(problem.title).font(.title2.bold())
            Text(problem.message)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
            Button(problem.actionTitle) {
                switch problem {
                case .microphoneDenied:
                    #if canImport(UIKit)
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    #endif
                case .modelUnavailable:
                    Task { await session.performListeningAction() }
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(32)
        .accessibilityIdentifier("listeningProblem")
    }
}
