import Feed
import Foundation
import Listening
import Observation
import RulesContent
import TermMatcher

/// The settings in Settings → Listening that change how a session behaves.
public struct ListeningSettings: Equatable, Sendable {
    public var commandsEnabled: Bool
    public var chimeEnabled: Bool
    /// Seconds without a touch before a held feed resumes.
    public var resumeAfter: TimeInterval

    public init(commandsEnabled: Bool = true, chimeEnabled: Bool = true, resumeAfter: TimeInterval = 20) {
        self.commandsEnabled = commandsEnabled
        self.chimeEnabled = chimeEnabled
        self.resumeAfter = resumeAfter
    }
}

/// The live pipeline: transcript events go to the matcher, detections go to the feed, and segments go to the strip.
@MainActor
@Observable
public final class SessionModel {
    public private(set) var feed = FeedModel()
    public private(set) var transcript = TranscriptBuffer()
    public private(set) var muteToast: MuteToast?
    public private(set) var device = DeviceConditions()
    /// Words selected in the strip for a correction, if any.
    public private(set) var stripSelection: StripSelection?
    public let listening: ListeningController
    public private(set) var library: ContentLibrary
    public var settings = ListeningSettings() {
        didSet { applySettings() }
    }
    private var preferences: TermPreferences
    @ObservationIgnored private var detector: DetectionEngine
    @ObservationIgnored private var settling = SettledText()
    /// Detections applied from in-progress text that finalized text hasn't confirmed yet, with when they were applied.
    @ObservationIgnored private var unconfirmed: [(detection: Detection, at: Date)] = []
    @ObservationIgnored private let store: any TermPreferencesStore
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let chime: @MainActor () -> Void

    public init(
        library: ContentLibrary,
        engine: any TranscriptionEngine,
        preferences store: any TermPreferencesStore = NoPreferencesStore(),
        now: @escaping @MainActor () -> Date = { Date() },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        chime: @escaping @MainActor () -> Void = {}
    ) {
        let saved = store.load()
        self.library = library
        self.store = store
        self.preferences = saved
        self.detector = DetectionEngine(index: library.index, muted: saved.muted)
        self.listening = ListeningController(engine: engine, sleep: sleep)
        self.now = now
        self.chime = chime
        restorePins()
        applySettings()
        listening.onEvent = { [weak self] event in self?.handle(event) }
        listening.onStatusChange = { [weak self] status in
            // In-progress text from a session that ended (pause, interruption, restart) must not reappear later.
            if status != .listening { self?.clearInProgress() }
        }
    }

    /// How long an early detection waits to be confirmed by finalized text. Longer than Dictation's 60-second limit.
    static let unconfirmedLifetime: TimeInterval = 90

    public func handle(_ event: TranscriptEvent) {
        switch event {
        case .volatile(let text):
            transcript.setVolatile(text)
            if transcript.volatile == nil {
                settling.clear()
            } else {
                settling.update(text, at: now())
            }
            previewInProgress()
        case .finalized(let text):
            let at = now()
            let segment = detector.process(text, at: at)
            dropExpired(at: at)
            var newDetections: [Detection] = []
            for detection in segment.detections {
                if let index = unconfirmed.firstIndex(where: { $0.detection == detection }) {
                    unconfirmed.remove(at: index)
                } else {
                    newDetections.append(detection)
                }
            }
            apply(newDetections, at: at)
            transcript.append(segment, at: at)
            settling.clear()
            if let stripSelection, transcript.line(id: stripSelection.first.lineID) == nil {
                self.stripSelection = nil
            }
        }
    }

    /// Applies what has already settled in the in-progress text, so terms appear without waiting for the
    /// transcriber to finalize. Each detection is applied once: finalized text that confirms it is skipped.
    private func previewInProgress() {
        guard let text = transcript.volatile?.text else { return }
        let at = now()
        let preview = detector.preview(text, settledTokens: settling.settledCount(at: at))
        transcript.showPreview(preview)
        dropExpired(at: at)
        var waiting = unconfirmed.map(\.detection)
        var newDetections: [Detection] = []
        for detection in preview.detections {
            if let index = waiting.firstIndex(of: detection) {
                waiting.remove(at: index)
            } else {
                newDetections.append(detection)
                unconfirmed.append((detection, at))
            }
        }
        apply(newDetections, at: at)
    }

    private func apply(_ detections: [Detection], at: Date) {
        for detection in detections {
            feed.apply(detection, at: at)
        }
        if settings.chimeEnabled, detections.contains(where: { if case .asked = $0 { true } else { false } }) {
            chime()
        }
    }

    private func dropExpired(at now: Date) {
        unconfirmed.removeAll { now.timeIntervalSince($0.at) > Self.unconfirmedLifetime }
    }

    private func clearInProgress() {
        transcript.setVolatile(nil)
        settling.clear()
    }

    /// Call about once a second: resumes a held feed after the idle period, matches in-progress text that has
    /// settled since the last update, and hides the mute message after five seconds.
    public func tick() {
        let at = now()
        feed.tick(now: at)
        previewInProgress()
        if let muteToast, at.timeIntervalSince(muteToast.shownAt) >= MuteToast.duration {
            self.muteToast = nil
        }
    }

    public func performListeningAction() async {
        switch ListeningAction(status: listening.status) {
        case .start, .resume, .retry:
            listening.start()
        case .pause:
            await listening.pause()
            clearInProgress()
        }
    }

    // MARK: Feed

    /// Opens an item in the reader. Like any touch, this holds the feed.
    public func select(_ key: FeedItemKey) {
        feed.select(key, at: now())
    }

    /// Tapping a highlighted span in the strip.
    public func selectHighlight(_ keys: Set<TermKey>) {
        guard !keys.isEmpty else { return }
        select(.terms(keys))
    }

    /// Opens a search result. It joins the top of the feed like an asked term, even a muted one,
    /// and holds the feed so it stays open for reading.
    public func openSearchResult(_ term: TermKey) {
        let at = now()
        feed.apply(.asked(keys: [term]), at: at)
        feed.select(.terms([term]), at: at)
    }

    /// Any touch on the list or reader holds the feed.
    public func touch() {
        feed.touch(at: now())
    }

    public func showNew() {
        feed.showNew()
    }

    /// How much of the hold is left (1 down to 0), or nil when the feed isn't held.
    public func holdRemainingFraction(at date: Date = Date()) -> Double? {
        feed.holdRemainingFraction(at: date)
    }

    /// Ends a hold early, so the feed auto-populates again without waiting out the idle period.
    public func resumeAutoDetect() {
        feed.showNew()
    }

    /// Removes everything except pinned items.
    public func clearFeed() {
        feed.clear()
    }

    // MARK: Content

    /// Switches to new content after packs change. Matching uses the new index, items whose terms are gone
    /// leave the feed, and saved pins reappear, in pin order, once all their terms are available again.
    /// Lines still in the strip get their highlights recomputed, so newly corrected words light up.
    public func replaceLibrary(_ library: ContentLibrary) {
        self.library = library
        detector.index = library.index
        let highlighter = DetectionEngine(index: library.index, muted: preferences.muted, commandsEnabled: settings.commandsEnabled)
        transcript.rehighlight { highlighter.preview($0, settledTokens: .max).highlights }
        for item in feed.pinned {
            feed.unpin(item.id)
        }
        let gone = Set(feed.heard.flatMap { item -> [TermKey] in
            guard case .terms(let keys) = item.id else { return [] }
            return keys.filter { library.entry(for: $0) == nil }
        })
        for term in gone.sorted() {
            _ = feed.removeTerm(term)
        }
        restorePins()
    }

    /// Shows each saved pin whose terms are all in the library. The others stay saved but hidden.
    private func restorePins() {
        let at = now()
        for keys in preferences.pinned where keys.allSatisfy({ library.entry(for: $0) != nil }) {
            feed.pin(.terms(keys), displaySize: library.displaySize(for: keys), at: at)
        }
    }

    // MARK: Corrections

    /// Long-pressing a finalized word in the strip starts a selection there. Like any touch, it holds the feed.
    /// In-progress words can't be selected.
    public func beginSelection(at word: StripWord) {
        guard let source = word.source else { return }
        stripSelection = StripSelection(word: source)
        touch()
    }

    /// Tapping a word while selecting. A finalized word, on any line, extends the selection; an in-progress
    /// word cancels it.
    public func tapWhileSelecting(_ word: StripWord) {
        guard var selection = stripSelection, let source = word.source else {
            cancelSelection()
            return
        }
        selection.extend(to: source)
        stripSelection = selection
        touch()
    }

    /// Dragging the selection's start handle onto a finalized word.
    public func moveSelectionStart(to word: StripWord) {
        guard var selection = stripSelection, let source = word.source else { return }
        selection.moveStart(to: source)
        stripSelection = selection
    }

    /// Dragging the selection's end handle onto a finalized word.
    public func moveSelectionEnd(to word: StripWord) {
        guard var selection = stripSelection, let source = word.source else { return }
        selection.moveEnd(to: source)
        stripSelection = selection
    }

    public func cancelSelection() {
        stripSelection = nil
    }

    /// The selected words as the strip shows them, without punctuation at either end: "vein on" from "vein on the rug."
    /// Lines are joined with a space, and punctuation between them stays: "rug. Fireball".
    public var selectedText: String? {
        guard let selection = stripSelection else { return nil }
        var parts: [Substring] = []
        for lineID in selection.first.lineID...selection.last.lineID {
            guard let line = transcript.line(id: lineID) else { return nil }
            let text = line.segment.text
            let ranges = StripWords.wordRanges(in: text)
            let start = lineID == selection.first.lineID ? selection.first.index : 0
            let end = lineID == selection.last.lineID ? selection.last.index : ranges.count - 1
            guard start <= end, end < ranges.count else { return nil }
            parts.append(text[ranges[start].lowerBound..<ranges[end].upperBound])
        }
        return parts.joined(separator: " ").trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    }

    /// What the correction picker suggests before anything is typed: up to three card terms that are closest to
    /// the selection, then terms surfaced in the last five minutes, newest first. No term appears twice.
    public func correctionSuggestions(for text: String) -> [TermKey] {
        let at = now()
        let recent = (feed.heard + feed.pinned)
            .filter { $0.heardCount > 0 && at.timeIntervalSince($0.lastSurfacedAt) <= 300 }
            .sorted { $0.lastSurfacedAt > $1.lastSurfacedAt }
            .flatMap { item -> [TermKey] in
                guard case .terms(let keys) = item.id else { return [] }
                return keys.sorted()
            }
        var seen = Set<TermKey>()
        return (library.index.closestCardTerms(to: text, limit: 3) + recent).filter { seen.insert($0).inserted }
    }

    /// After a correction is saved and the library includes it: the selection ends, and the term appears at the
    /// top of the feed, open in the reader, as if it had just been heard.
    public func showCorrected(_ term: TermKey) {
        stripSelection = nil
        guard library.entry(for: term) != nil else { return }
        feed.reveal([term], displaySize: library.displaySize(for: term), at: now())
    }

    // MARK: Pins

    public func isPinned(_ key: FeedItemKey) -> Bool {
        feed.pinned.contains { $0.id == key }
    }

    public func pin(_ key: FeedItemKey) {
        guard case .terms(let keys) = key, !isPinned(key) else { return }
        feed.pin(key, displaySize: library.displaySize(for: keys), at: now())
        preferences.pinned.removeAll { $0 == keys }
        preferences.pinned.append(keys)
        store.save(preferences)
    }

    public func unpin(_ key: FeedItemKey) {
        guard case .terms(let keys) = key else { return }
        feed.unpin(key)
        preferences.pinned.removeAll { $0 == keys }
        store.save(preferences)
    }

    // MARK: Mutes

    public func isMuted(_ term: TermKey) -> Bool {
        preferences.muted.contains(term)
    }

    /// Stops automatic detection of these terms and removes them from the feed. Voice commands still find them.
    public func mute(_ terms: Set<TermKey>) {
        let newTerms = terms.subtracting(preferences.muted)
        guard !newTerms.isEmpty else { return }
        var removed: [RemovedTerm] = []
        for term in newTerms.sorted() {
            if let record = feed.removeTerm(term) { removed.append(record) }
        }
        preferences.muted.formUnion(newTerms)
        detector.muted = preferences.muted
        store.save(preferences)
        let names = library.entries(for: newTerms).map(\.labelWithCategory)
        muteToast = MuteToast(
            message: "Muted \(ListFormatter.localizedString(byJoining: names)) for automatic detection.",
            terms: newTerms,
            removed: removed,
            shownAt: now()
        )
    }

    /// Undoes the mute in the current mute message.
    public func undoMute() {
        guard let muteToast else { return }
        for record in muteToast.removed.reversed() {
            feed.undoRemove(record)
        }
        unmute(muteToast.terms)
        self.muteToast = nil
    }

    public func unmute(_ terms: Set<TermKey>) {
        preferences.muted.subtract(terms)
        detector.muted = preferences.muted
        store.save(preferences)
    }

    // MARK: Device

    /// Shows battery and heat banners, and pauses listening when the iPad is critically hot.
    public func updateDevice(_ conditions: DeviceConditions) async {
        device = conditions
        if conditions.requiresPause, listening.isActive {
            await listening.pause()
            clearInProgress()
        }
    }

    // MARK: Presentation

    public var stripWords: [StripWord] {
        StripWords.build(lines: transcript.lines, volatile: listening.status == .listening ? transcript.volatile : nil)
    }

    public var statusMessage: String? {
        StatusMessage.text(for: listening.status)
    }

    public var indicator: IndicatorState {
        IndicatorState(status: listening.status, feedFrozen: feed.isFrozen)
    }

    public var problem: ListeningProblem? {
        ListeningProblem(status: listening.status)
    }

    /// The engine named in the strip's label: the running one once known, otherwise the configured one.
    public var engineKind: EngineKind {
        listening.info?.kind ?? listening.engine.kind
    }

    /// A list row's name: "Fireball", or "Light / Light" for an ambiguous item.
    public func title(for key: FeedItemKey) -> String {
        switch key {
        case .terms(let keys): library.readerEntries(for: keys).map(\.name).joined(separator: " / ")
        case .notFound(let query): "Couldn't find “\(query)”"
        }
    }

    private func applySettings() {
        detector.commandsEnabled = settings.commandsEnabled
        feed.resumeAfter = settings.resumeAfter
    }
}

/// For tests and previews: remembers nothing.
public struct NoPreferencesStore: TermPreferencesStore {
    public init() {}
    public func load() -> TermPreferences { TermPreferences() }
    public func save(_ preferences: TermPreferences) {}
}
