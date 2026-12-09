import Feed
import LiveSession
import RulesContent
import SwiftUI

/// A stand-in for the main screen's list and reader so the strip can be tried at the table.
/// The main-screen step replaces this file.
struct InterimFeedView: View {
    let session: SessionModel

    var body: some View {
        HStack(spacing: 0) {
            List(session.feed.pinned + session.feed.heard) { item in
                Button { session.select(item.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title(for: item.id))
                            .font(item.displaySize == .card ? .headline : .subheadline)
                            .foregroundStyle(item.displaySize == .card ? .primary : .secondary)
                        Text(item.origin == .asked ? "Asked" : "Heard \(item.heardCount)×")
                            .font(.caption)
                            .foregroundStyle(item.origin == .asked ? Theme.gold : .secondary)
                    }
                }
                .listRowBackground(item.id == session.feed.selection ? Color.white.opacity(0.08) : Color.clear)
            }
            .listStyle(.plain)
            .frame(maxWidth: 320)
            .accessibilityIdentifier("feedList")

            Divider()

            ScrollView {
                reader
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
            }
            .accessibilityIdentifier("reader")
        }
    }

    @ViewBuilder
    private var reader: some View {
        switch session.feed.selection {
        case .terms(let keys)?:
            VStack(alignment: .leading, spacing: 20) {
                ForEach(session.library.entries(for: keys)) { entry in
                    VStack(alignment: .leading, spacing: 8) {
                        Text([Theme.label(for: entry.category), entry.subtitle].compactMap { $0 }.uniqued().joined(separator: " · "))
                            .font(.subheadline)
                            .foregroundStyle(Theme.color(for: entry.category))
                        Text(entry.name).font(.largeTitle.bold())
                        ForEach(entry.facts, id: \.self) { fact in
                            Text("**\(fact.label):** \(fact.value)")
                        }
                        Text(Self.markdown(entry.body))
                    }
                }
            }
        case .notFound(let query)?:
            Text("Couldn't find “\(query)”").font(.title2)
        case nil:
            Text("Heard terms appear here.").foregroundStyle(.secondary)
        }
    }

    private func title(for key: FeedItemKey) -> String {
        switch key {
        case .terms(let keys): session.library.entries(for: keys).map(\.name).joined(separator: " / ")
        case .notFound(let query): "Couldn't find “\(query)”"
        }
    }

    static func markdown(_ body: String) -> AttributedString {
        (try? AttributedString(markdown: body, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(body)
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
