import LiveSession
import PackStore
import SwiftUI
import UniformTypeIdentifiers

/// Settings → Content packs: turn packs on and off, drag to set priority, swipe to delete, and import.
struct PackListView: View {
    let packs: PackManager
    @State private var choosingFile = false

    var body: some View {
        List {
            Section {
                ForEach(packs.packs) { pack in
                    Toggle(isOn: Binding(get: { pack.isEnabled }, set: { packs.setEnabled($0, packID: pack.id) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pack.name)
                            Text(pack.details).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("packToggle.\(pack.id)")
                    .deleteDisabled(pack.isBuiltIn)
                }
                .onMove { packs.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { offsets in
                    for id in offsets.map({ packs.packs[$0].id }) {
                        packs.delete(packID: id)
                    }
                }
            } footer: {
                Text("When two packs have the same term, the reader shows the pack higher in this list first. Drag to reorder. Turned-off packs aren't detected or searched.")
            }
        }
        .navigationTitle("Content packs")
        .toolbar {
            ToolbarItem {
                Button("Import", systemImage: "square.and.arrow.down") { choosingFile = true }
                    .accessibilityIdentifier("importPackButton")
            }
            #if os(iOS)
            ToolbarItem { EditButton() }
            #endif
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                packs.importFile(at: url)
            }
        }
    }
}

/// Shows import results and pack errors. Apply it to the frontmost view only (`isActive`), so a notice
/// is never presented twice.
struct PackNoticePresenter: ViewModifier {
    let packs: PackManager
    let isActive: Bool

    func body(content: Content) -> some View {
        let notice = isActive ? packs.notice : nil
        content
            .alert(notice?.title ?? "", isPresented: showing(notice) { $0.kind == .confirmReplace }) {
                Button("Replace", role: .destructive) { packs.confirmReplace() }
                Button("Cancel", role: .cancel) { packs.notice = nil }
            } message: {
                Text(notice?.message ?? "")
            }
            .background {
                Color.clear
                    .alert(notice?.title ?? "", isPresented: showing(notice) { [.added, .updated, .failed].contains($0.kind) }) {
                        Button("OK") { packs.notice = nil }
                    } message: {
                        Text(notice?.message ?? "")
                    }
            }
            .sheet(isPresented: showing(notice) { $0.kind == .rejected }) {
                if case .rejected(_, let reasons) = notice {
                    ImportProblemsView(title: notice?.title ?? "", message: notice?.message ?? "", reasons: reasons) { packs.notice = nil }
                }
            }
    }

    /// True while `notice` is showing and matches. Dismissing clears the notice only if it's still the one shown,
    /// so a notice set by a button (Replace → Updated) isn't wiped by the dismissal that follows.
    private func showing(_ notice: PackNotice?, _ matches: @escaping (PackNotice) -> Bool) -> Binding<Bool> {
        Binding(
            get: { notice.map(matches) ?? false },
            set: { isShown in
                if !isShown, packs.notice == notice { packs.notice = nil }
            }
        )
    }
}

private extension PackNotice {
    enum Kind { case added, updated, confirmReplace, rejected, failed }

    var kind: Kind {
        switch self {
        case .added: .added
        case .updated: .updated
        case .confirmReplace: .confirmReplace
        case .rejected: .rejected
        case .failed: .failed
        }
    }
}

private struct ImportProblemsView: View {
    let title: String
    let message: String
    let reasons: [String]
    let done: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(reasons.enumerated()), id: \.offset) { _, reason in
                        Text(reason)
                    }
                } header: {
                    Text(message)
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done)
                }
            }
        }
        .accessibilityIdentifier("importProblems")
    }
}
