import LiveSession
import RulesContent
import SwiftUI
import TermMatcher

/// "Treat as…": picks the term a misheard phrase should find. Suggestions show until the user searches.
struct CorrectionPickerView: View {
    let session: SessionModel
    let packs: PackManager
    let phrase: String
    @State private var query = ""
    @State private var results: [TermKey] = []
    @State private var suggestions: [TermKey] = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let block = CorrectionCheck.phraseBlock(phrase) {
                    ContentUnavailableView {
                        Label("Can't save “\(phrase)”", systemImage: "nosign")
                    } description: {
                        Text(CorrectionCheck.message(for: block))
                    }
                } else {
                    termList
                }
            }
            .navigationTitle("Treat “\(phrase)” as…")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .navigationDestination(for: TermKey.self) { key in
                CorrectionConfirmView(
                    check: CorrectionCheck(text: phrase, term: key, library: session.library, everyday: .english),
                    library: session.library
                ) {
                    packs.addCorrection(phrase, for: key)
                    dismiss()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .onAppear { suggestions = session.correctionSuggestions(for: phrase) }
    }

    private var termList: some View {
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        return List {
            Section(searching ? "Results" : "Suggestions") {
                ForEach(searching ? results : suggestions, id: \.self) { key in
                    if let entry = session.library.entry(for: key) {
                        NavigationLink(value: key) {
                            HStack(spacing: 8) {
                                Text(entry.name).font(.body.weight(.semibold))
                                CategoryTag(category: entry.category)
                            }
                        }
                        .accessibilityIdentifier("correctionTerm.\(entry.name)")
                    }
                }
            }
        }
        .overlay {
            if searching, results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        #if os(iOS)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search terms")
        #else
        .searchable(text: $query, prompt: "Search terms")
        #endif
        .autocorrectionDisabled()
        .onChange(of: query) { results = packs.search(query) }
    }
}

/// Shows what saving will do, with any warnings, before the user saves.
struct CorrectionConfirmView: View {
    let check: CorrectionCheck
    let library: ContentLibrary
    let onSave: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent("Heard", value: "“\(check.phrase)”")
                LabeledContent("Treat as", value: library.label(for: check.term))
            } footer: {
                if check.canSave {
                    Text("From now on, “\(check.phrase)” in the transcript finds \(library.label(for: check.term)).")
                }
            }
            if let message = check.blockMessage(library: library) {
                Section {
                    Label(message, systemImage: "nosign")
                        .accessibilityIdentifier("correctionBlock")
                }
            }
            if !check.warnings.isEmpty {
                Section {
                    ForEach(check.warnings, id: \.self) { warning in
                        Label(check.message(for: warning, library: library), systemImage: "exclamationmark.triangle")
                            .foregroundStyle(Theme.gold)
                    }
                }
            }
            Section {
                Button(check.warnings.isEmpty ? "Save" : "Save anyway", action: onSave)
                    .disabled(!check.canSave)
                    .accessibilityIdentifier("saveCorrectionButton")
            }
        }
        .navigationTitle("Correction")
    }
}

/// Settings → Corrections: every saved correction, including inactive ones.
struct CorrectionsListView: View {
    let session: SessionModel
    let packs: PackManager
    @State private var query = ""

    var body: some View {
        List {
            ForEach(shown, id: \.self) { correction in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(correction.phrase) → \(session.library.label(for: correction.term))")
                    if !session.library.isActive(correction) {
                        Text("Inactive (term not in any enabled pack)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("correction.\(correction.phrase)")
            }
            .onDelete { offsets in
                let shown = shown
                for offset in offsets { packs.deleteCorrection(shown[offset]) }
            }
        }
        .overlay {
            if packs.corrections.isEmpty {
                ContentUnavailableView(
                    "No corrections",
                    systemImage: "text.badge.checkmark",
                    description: Text("Long-press misheard words in the live transcript, then choose Treat as….")
                )
            } else if shown.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: "Search corrections")
        .navigationTitle("Corrections")
    }

    private var shown: [Correction] {
        let words = Normalizer.tokens(query)
        guard !words.isEmpty else { return packs.corrections }
        return packs.corrections.filter { correction in
            let text = Normalizer.tokens("\(correction.phrase) \(session.library.label(for: correction.term))").joined(separator: " ")
            return words.allSatisfy(text.contains)
        }
    }
}
