import Feed
import LiveSession
import RulesContent
import SwiftUI

/// The left column: pinned items in pin order (marked with a pin), then heard items newest first, with chips grouped into rows.
struct FeedListView: View {
    let session: SessionModel
    @State private var confirmingClear = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Feed").font(.headline).foregroundStyle(.secondary)
                Spacer()
                if !session.feed.heard.isEmpty {
                    Button("Clear") { confirmingClear = true }
                        .accessibilityIdentifier("clearFeedButton")
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            TimelineView(.periodic(from: .now, by: 15)) { context in
                List {
                    Section {
                        ForEach(session.feed.pinned) { item in
                            FeedItemRow(session: session, item: item, now: context.date, isPinned: true)
                        }
                    }
                    Section {
                        ForEach(FeedRows.build(session.feed.heard)) { row in
                            switch row {
                            case .item(let item):
                                FeedItemRow(session: session, item: item, now: context.date, isPinned: false)
                            case .chipGroup(let items):
                                ChipGroupRow(session: session, items: items)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .overlay {
                    if session.feed.pinned.isEmpty, session.feed.heard.isEmpty {
                        ContentUnavailableView("Nothing heard yet", systemImage: "ear", description: Text("Terms you mention appear here."))
                    }
                }
            }
        }
        .accessibilityIdentifier("feedList")
        .confirmationDialog("Clear the feed?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear feed", role: .destructive) { session.clearFeed() }
        } message: {
            Text("Pinned items stay.")
        }
    }
}

private struct FeedItemRow: View {
    let session: SessionModel
    let item: FeedItem
    let now: Date
    let isPinned: Bool

    var body: some View {
        let title = session.title(for: item.id)
        Button { session.select(item.id) } label: {
            content(title: title)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(session.feed.selection == item.id ? Color.white.opacity(0.1) : Color.clear)
        .accessibilityIdentifier("feedRow.\(title)")
        .modifier(FeedItemActions(session: session, key: item.id))
    }

    @ViewBuilder
    private func content(title: String) -> some View {
        switch item.id {
        case .notFound:
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text("Asked").font(.caption.bold()).foregroundStyle(Theme.gold)
            }
        case .terms(let keys):
            if item.displaySize == .card {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        ForEach(Array(Set(keys.map(\.category))).sorted { $0.rawValue < $1.rawValue }, id: \.self) { CategoryTag(category: $0) }
                        Spacer()
                        trailing
                    }
                    Text(title).font(.title3.weight(.semibold))
                    if item.origin == .asked {
                        Text("Asked").font(.caption.bold()).foregroundStyle(Theme.gold)
                    }
                }
            } else {
                HStack {
                    Text(title).foregroundStyle(.secondary)
                    Spacer()
                    trailing
                }
            }
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if isPinned {
            Image(systemName: "pin.fill").font(.caption).foregroundStyle(Theme.gold).accessibilityLabel("Pinned")
        } else {
            Text(RelativeTime.text(since: item.lastSurfacedAt, now: now)).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Chips heard within a minute of each other share one dimmed row. Each name opens its own item.
private struct ChipGroupRow: View {
    let session: SessionModel
    let items: [FeedItem]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Text("·").foregroundStyle(.tertiary) }
                let title = session.title(for: item.id)
                Button(title) { session.select(item.id) }
                    .buttonStyle(.plain)
                    .foregroundStyle(session.feed.selection == item.id ? .primary : .secondary)
                    .accessibilityIdentifier("feedRow.\(title)")
                    .contextMenu { FeedItemMenu(session: session, key: item.id) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
}

/// Swipe right to pin, swipe left to mute, or long-press for both.
private struct FeedItemActions: ViewModifier {
    let session: SessionModel
    let key: FeedItemKey

    func body(content: Content) -> some View {
        if case .terms(let keys) = key {
            content
                .swipeActions(edge: .leading) {
                    Button(session.isPinned(key) ? "Unpin" : "Pin", systemImage: session.isPinned(key) ? "pin.slash" : "pin") {
                        session.isPinned(key) ? session.unpin(key) : session.pin(key)
                    }
                    .tint(Theme.gold)
                }
                .swipeActions(edge: .trailing) {
                    Button("Mute", systemImage: "speaker.slash") { session.mute(keys) }
                        .tint(.orange)
                }
                .contextMenu { FeedItemMenu(session: session, key: key) }
        } else {
            content
        }
    }
}

private struct FeedItemMenu: View {
    let session: SessionModel
    let key: FeedItemKey

    var body: some View {
        if case .terms(let keys) = key {
            Button(session.isPinned(key) ? "Unpin" : "Pin", systemImage: session.isPinned(key) ? "pin.slash" : "pin") {
                session.isPinned(key) ? session.unpin(key) : session.pin(key)
            }
            ForEach(session.library.readerEntries(for: keys)) { entry in
                Button(keys.count > 1 ? "Mute \(entry.labelWithCategory)" : "Mute", systemImage: "speaker.slash") {
                    session.mute([entry.termKey])
                }
            }
        }
    }
}
