import LiveSession
import RulesContent
import SwiftUI

/// The search field in the top bar.
struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search rules", text: $text)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .submitLabel(.search)
                .accessibilityIdentifier("searchField")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("clearSearchButton")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.fill.tertiary, in: Capsule())
        .frame(maxWidth: 320)
    }
}

/// Replaces the feed in the left column while there's a search. Tapping a result opens it in the reader.
struct SearchResultsView: View {
    let session: SessionModel
    let packs: PackManager
    let query: String
    @State private var results: [TermKey] = []

    var body: some View {
        List {
            ForEach(results, id: \.self) { key in
                if let entry = session.library.entry(for: key) {
                    SearchResultRow(session: session, entry: entry)
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .onChange(of: query, initial: true) { refresh() }
        .onChange(of: packs.revision) { refresh() }
    }

    private func refresh() {
        results = packs.search(query)
    }
}

private struct SearchResultRow: View {
    let session: SessionModel
    let entry: Entry

    var body: some View {
        Button { session.openSearchResult(entry.termKey) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        CategoryTag(category: entry.category)
                        if let subtitle = entry.subtitle, subtitle != entry.category.displayName {
                            Text(subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(entry.name).font(.title3.weight(.semibold))
                }
                Spacer()
                if session.isMuted(entry.termKey) {
                    Text("Muted")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.fill.secondary, in: Capsule())
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(session.feed.selection == .terms([entry.termKey]) ? Color.white.opacity(0.1) : Color.clear)
        .accessibilityIdentifier("searchResult.\(entry.name)")
    }
}
