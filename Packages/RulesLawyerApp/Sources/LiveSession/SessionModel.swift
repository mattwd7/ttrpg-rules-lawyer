import Feed
import Foundation
import Listening
import Observation
import RulesContent
import TermMatcher

/// The live pipeline: transcript events go to the matcher, detections go to the feed, and segments go to the strip.
@MainActor
@Observable
public final class SessionModel {
    public private(set) var feed = FeedModel()
    public private(set) var transcript = TranscriptBuffer()
    public let listening: ListeningController
    public let library: ContentLibrary
    @ObservationIgnored private var detector: DetectionEngine
    @ObservationIgnored private let now: @MainActor () -> Date

    public init(
        library: ContentLibrary,
        engine: any TranscriptionEngine,
        now: @escaping @MainActor () -> Date = { Date() },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.library = library
        self.detector = DetectionEngine(index: library.index)
        self.listening = ListeningController(engine: engine, sleep: sleep)
        self.now = now
        listening.onEvent = { [weak self] event in self?.handle(event) }
        listening.onStatusChange = { [weak self] status in
            // In-progress text from a session that ended (pause, interruption, restart) must not reappear later.
            if status != .listening { self?.transcript.setVolatile(nil) }
        }
    }

    public func handle(_ event: TranscriptEvent) {
        switch event {
        case .volatile(let text):
            transcript.setVolatile(text)
        case .finalized(let text):
            let at = now()
            let segment = detector.process(text, at: at)
            for detection in segment.detections {
                feed.apply(detection, at: at)
            }
            transcript.append(segment, at: at)
        }
    }

    /// Call about once a second: resumes a held feed after the idle period and drops old transcript lines.
    public func tick() {
        let at = now()
        feed.tick(now: at)
        transcript.prune(now: at)
    }

    public func performListeningAction() async {
        switch ListeningAction(status: listening.status) {
        case .start, .resume, .retry:
            listening.start()
        case .pause:
            await listening.pause()
            transcript.setVolatile(nil)
        }
    }

    /// Opens an item in the reader. Like any touch, this holds the feed.
    public func select(_ key: FeedItemKey) {
        feed.select(key, at: now())
    }

    /// Tapping a highlighted span in the strip.
    public func selectHighlight(_ keys: Set<TermKey>) {
        guard !keys.isEmpty else { return }
        select(.terms(keys))
    }

    public func touch() {
        feed.touch(at: now())
    }

    public func showNew() {
        feed.showNew()
    }

    public var stripWords: [StripWord] {
        StripWords.build(lines: transcript.lines, volatile: listening.status == .listening ? transcript.volatile : nil)
    }

    public var statusMessage: String? {
        StatusMessage.text(for: listening.status)
    }

    public var indicator: IndicatorState {
        IndicatorState(status: listening.status, feedFrozen: feed.isFrozen)
    }

    /// The engine named in the strip's label: the running one once known, otherwise the configured one.
    public var engineKind: EngineKind {
        listening.info?.kind ?? listening.engine.kind
    }
}
