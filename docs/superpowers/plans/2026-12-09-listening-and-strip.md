# Listening and Live Transcript Strip Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the first runnable iPad app. It listens with Apple's on-device speech engines, runs finalized text through the core matcher into the feed, and shows the live transcript strip with highlights, status text, and the engine label. Launching with `-demo` replays a script instead of using the microphone, for UI tests and for trying the app in the simulator.

**Architecture:** Two new local packages and a thin Xcode app.
- **`Packages/Listening`** (no app logic):
  - `TranscriptionEngine` is the protocol every engine implements. It emits volatile and finalized text.
  - `ListeningController` runs one engine: start, pause, automatic restarts with growing delays, interruptions, and route changes. It's fully tested with a fake engine.
  - `AppleSpeechEngine` wraps `SpeechTranscriber`, falling back to `DictationTranscriber`. `ScriptedEngine` is the demo engine.
  - `AudioInput` handles microphone permission, the audio session, the input name, and format conversion. `AudioSessionMonitor` turns system notifications into controller calls.
- **`Packages/RulesLawyerApp`** depends on the core package and `Listening`:
  - **`LiveSession`** (logic, fully tested):
    - `ContentLibrary` holds the loaded packs and the phrase index.
    - `SessionModel` is the pipeline from the engine to the `DetectionEngine`, the `FeedModel`, and the `TranscriptBuffer`.
    - `StripWords` turns transcript lines into styled words.
    - `ListeningPresentation` holds the indicator states, status text, and button actions.
  - **`AppUI`** (SwiftUI): the main screen's top bar, the strip, the indicator popover, the Listening section of Settings, and a temporary list and reader that step 3 replaces.
- **`App/RulesLawyer.xcodeproj`** is a hand-written project that uses synchronized folders. The app target is one file that shows `AppRootView`, plus the bundled pack as a resource. All code lives in the packages, so the project file rarely changes.

**Tech Stack:** Swift 6.4 (Xcode 27.2, iOS SDK 27.2), SwiftUI, Observation, Speech (`SpeechAnalyzer`, `SpeechTranscriber`, `DictationTranscriber`, `AssetInventory`), AVFoundation, Swift Testing, XCTest for UI tests.

**Depends on:**
- The [core logic plan](2026-12-08-core-logic.md), already merged to `main`. It supplies `RulesContent`, `TermMatcher`, and `Feed`.
- The [SRD converter plan](2026-12-09-srd-converter.md), merged, so `content/srd-5.1.json` exists. Task 5 tests and the app bundle both use it.

**Verified:**
- Every file block in this plan was extracted into a fresh copy of `main` and the generated pack, then built and tested one task at a time with Xcode 27.2. The intermediate test counts are the ones listed below.
- Final results: `Listening` has 16 tests and `RulesLawyerApp` has 24, all passing. Both packages build for iOS with no warnings.
- The 2 UI tests pass on the iPad Pro 13-inch (M5) simulator (iOS 27.2), and the demo screens were checked by eye.
- Not verifiable here: the real microphone and speech model on the iPad. Task 8 covers that by hand.
- Last verified 2026-12-09.

**Spec:**
- [`docs/superpowers/specs/2026-12-09-live-transcript-design.md`](../specs/2026-12-09-live-transcript-design.md): the whole "Live transcript strip" section and build order step 2.
- [`docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`](../specs/2026-12-08-rules-lawyer-v1-design.md): its listening and audio parts, the listening indicator, and the error table rows for the microphone, the model, and engine restarts.

## Global Constraints

- **Platforms:** `.iOS("26.0")` and `.macOS("26.0")` for both packages, so all logic tests run with `swift test` on the Mac. The app target is iPad only (`TARGETED_DEVICE_FAMILY = 2`), iOS 26.0, every orientation. swift-tools-version 6.0 (Swift 6 language mode).
- **Privacy, which is non-negotiable:**
  - The app never saves audio or transcripts.
  - Audio buffers go straight from the tap to the analyzer.
  - `TranscriptBuffer` (in memory, 60 seconds) is the only place transcript text lives.
  - Nothing in this plan writes transcript text to disk, logs, or `UserDefaults`.
- **Matching runs only on finalized text.** Volatile text is display-only.
- **Engines:**
  - Use `SpeechTranscriber` when `SpeechTranscriber.isAvailable` is true. Otherwise use `DictationTranscriber` with the far-field content hint, punctuation, and the contextual strings in `SpeechHints`.
  - `AnalyzerInputConverter` is iOS 27 only, so audio conversion uses `AVAudioConverter`.
  - The speech model downloads through `AssetInventory` on first start. The status shows "Downloading the speech model…" while it does.
- **Restarts:**
  - Any non-permanent failure, or a stream that ends, restarts the engine after 1, 2, 4, 8, 16, then 30 seconds; the 30-second delay repeats. Any event resets the delay to 1 second.
  - Permanent failures stop with a plain message and a "Try again" button: microphone denied, model unavailable, or unsupported language.
- **Audio session:** `.playAndRecord`, mode `.default`, options `.defaultToSpeaker`, `.allowBluetoothHFP`, and `.mixWithOthers`. The app declares the background `audio` mode so listening continues while the iPad is locked, and it disables the idle timer while listening.
- **Strip wording, from the spec:** "Not listening. Tap Start listening.", "Paused", "Reconnecting…", "Not listening: microphone permission is off", "Not listening: speech model unavailable". The engine names are "Apple Speech", "Apple Dictation", "Whisper", and "Demo transcript".
- **Signing:** `App/Config/Local.xcconfig` holds `DEVELOPMENT_TEAM` and is git-ignored. Don't put a team ID in `project.pbxproj`. Simulator builds and tests need no team.
- **Bundle ID:** `com.matthewdick.ruleslawyer`; the UI tests use `com.matthewdick.ruleslawyer.uitests`. Display name "Rules Lawyer".
- **Don't modify `Packages/RulesLawyerCore` or `content/`.** If something there seems wrong, stop and report.
- **`project.pbxproj` and the scheme are copied byte for byte.** They use tabs. Don't let Xcode "fix" or upgrade the project during the plan.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Responsibility |
|---|---|
| `Packages/Listening/Sources/Listening/TranscriptionEngine.swift` | Engine protocol, events, engine kinds and info, failures |
| `Packages/Listening/Sources/Listening/ListeningController.swift` | Status, start and pause, restarts, interruptions |
| `Packages/Listening/Sources/Listening/ScriptedEngine.swift` | The demo engine |
| `Packages/Listening/Sources/Listening/AudioInput.swift` | Microphone permission, audio session, input name, `BufferConverter` |
| `Packages/Listening/Sources/Listening/AppleSpeechEngine.swift` | `SpeechTranscriber` or `DictationTranscriber` through `SpeechAnalyzer` |
| `Packages/Listening/Sources/Listening/AudioSessionMonitor.swift` | Interruption and route-change notifications |
| `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift` | Loaded packs and the phrase index |
| `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift` | Styled words for the strip |
| `Packages/RulesLawyerApp/Sources/LiveSession/ListeningPresentation.swift` | Indicator state, status text, button action |
| `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift` | The live pipeline the views observe |
| `Packages/RulesLawyerApp/Sources/LiveSession/DemoScript.swift` | Lines the demo engine replays |
| `Packages/RulesLawyerApp/Sources/LiveSession/SpeechHints.swift` | Contextual strings for Dictation |
| `Packages/RulesLawyerApp/Sources/AppUI/*.swift` | SwiftUI views |
| `App/RulesLawyer.xcodeproj` | The app and UI-test targets, and the shared scheme |
| `App/Config/` | `Info.plist` (background audio), `Base.xcconfig`, and `Local.xcconfig.example` |
| `App/RulesLawyer/RulesLawyerApp.swift` | `@main` |
| `App/RulesLawyerUITests/LiveStripUITests.swift` | Demo-mode UI tests |

Commands run from the repository root.

---

### Task 1: Listening package and controller

**Files:**
- Create: `Packages/Listening/Package.swift`
- Create: `Packages/Listening/Sources/Listening/TranscriptionEngine.swift`
- Create: `Packages/Listening/Sources/Listening/ListeningController.swift`
- Test: `Packages/Listening/Tests/ListeningTests/FakeEngine.swift`
- Test: `Packages/Listening/Tests/ListeningTests/ListeningControllerTests.swift`

**Interfaces:**
- Produces:
  - `TranscriptEvent`: `.volatile(String)` or `.finalized(String)`.
  - `EngineKind`: `appleSpeech`, `appleDictation`, `whisper`, or `demo`, each with a `displayName`.
  - `EngineInfo(kind:locale:inputName:)`, with `localeName`.
  - `ListeningFailure`, with `isPermanent`.
  - `TranscriptionSession(info:events:)`.
  - `protocol TranscriptionEngine: AnyObject, Sendable`, with `kind`, `start(onDownloadingModel:) async throws -> TranscriptionSession`, and `stop() async`.
  - `ListeningStatus`.
  - `@MainActor @Observable ListeningController(engine:sleep:)`:
    - Properties: `status`, `info`, `onEvent`, `engine`, `isActive`.
    - Methods: `start()`, `pause()`, `interruptionBegan()`, `interruptionEnded()`, `routeChanged()`.
    - `static retryDelays`.

- [ ] **Step 1: Confirm the prerequisites are in place**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | tail -3 && ls -l content/srd-5.1.json`
Expected: the core tests pass and the pack file exists. If either is missing, stop: the core logic and SRD converter plans must be merged first.

- [ ] **Step 2: Create the manifest**

**File: `Packages/Listening/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Listening",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "Listening", targets: ["Listening"]),
    ],
    targets: [
        .target(name: "Listening"),
        .testTarget(name: "ListeningTests", dependencies: ["Listening"]),
    ]
)
```

- [ ] **Step 3: Write the failing tests**

The fake engine is scripted step by step: each `start()` takes the next step. Its download step waits until the test calls `finishDownload()`, so the test sees the downloading status without racing the controller. The injected `sleep` records the restart delays instead of waiting.

**File: `Packages/Listening/Tests/ListeningTests/FakeEngine.swift`**
```swift
import Foundation
import Synchronization
@testable import Listening

/// A scriptable engine: each `start()` takes the next step. `.stream` hands the test a continuation to drive.
/// `.downloadThenStream` reports a model download and waits until the test calls `finishDownload()`.
final class FakeEngine: TranscriptionEngine {
    enum Step {
        case fail(ListeningFailure)
        case downloadThenStream
        case stream
    }

    private let download = AsyncStream.makeStream(of: Void.self)

    func finishDownload() {
        download.continuation.yield()
    }

    struct State {
        var steps: [Step]
        var continuations: [AsyncThrowingStream<TranscriptEvent, any Error>.Continuation] = []
        var startCount = 0
        var stopCount = 0
    }

    let kind = EngineKind.demo
    let state: Mutex<State>

    init(_ steps: [Step]) {
        state = Mutex(State(steps: steps))
    }

    var startCount: Int { state.withLock { $0.startCount } }
    var stopCount: Int { state.withLock { $0.stopCount } }
    var current: AsyncThrowingStream<TranscriptEvent, any Error>.Continuation? { state.withLock { $0.continuations.last } }

    func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        let step = state.withLock { state -> Step in
            state.startCount += 1
            return state.steps.isEmpty ? .stream : state.steps.removeFirst()
        }
        switch step {
        case .fail(let failure):
            throw failure
        case .downloadThenStream:
            await onDownloadingModel()
            for await _ in download.stream { break }
        case .stream:
            break
        }
        let (events, continuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        state.withLock { $0.continuations.append(continuation) }
        return TranscriptionSession(info: EngineInfo(kind: kind, locale: Locale(identifier: "en-US"), inputName: "Fake mic"), events: events)
    }

    func stop() async {
        state.withLock { state in
            state.stopCount += 1
            state.continuations.last?.finish()
        }
    }
}

/// Records requested delays and returns at once.
final class SleepRecorder: Sendable {
    private let delays = Mutex<[Duration]>([])
    var recorded: [Duration] { delays.withLock { $0 } }

    var sleep: @Sendable (Duration) async throws -> Void {
        { [self] duration in delays.withLock { $0.append(duration) } }
    }
}

/// Lets the controller's task run until `condition` holds, or gives up after many turns.
@MainActor
func eventually(_ condition: () -> Bool) async {
    for _ in 0..<10_000 where !condition() {
        await Task.yield()
    }
}
```

**File: `Packages/Listening/Tests/ListeningTests/ListeningControllerTests.swift`**
```swift
import Foundation
import Testing
@testable import Listening

@MainActor
@Suite struct ListeningControllerTests {
    @Test func startListensAndForwardsEvents() async {
        let engine = FakeEngine([.stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        var received: [TranscriptEvent] = []
        controller.onEvent = { received.append($0) }

        #expect(controller.status == .notStarted)
        controller.start()
        #expect(controller.status == .starting)
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(controller.info == EngineInfo(kind: .demo, locale: Locale(identifier: "en-US"), inputName: "Fake mic"))

        engine.current?.yield(.volatile("rules"))
        engine.current?.yield(.finalized("Rules lawyer"))
        await eventually { received.count == 2 }
        #expect(received == [.volatile("rules"), .finalized("Rules lawyer")])
    }

    @Test func pauseStopsAndStartResumes() async {
        let engine = FakeEngine([.stream, .stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        await eventually { controller.status == .listening }

        await controller.pause()
        #expect(controller.status == .paused)
        #expect(engine.stopCount == 1)
        #expect(controller.isActive == false)

        controller.start()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(engine.startCount == 2)
    }

    @Test func startWhileActiveDoesNothing() async {
        let engine = FakeEngine([.stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        controller.start()
        await eventually { controller.status == .listening }
        controller.start()
        await eventually { engine.startCount > 1 }
        #expect(engine.startCount == 1)
    }

    @Test func permanentFailureStopsWithoutRetrying() async {
        let engine = FakeEngine([.fail(.microphoneDenied)])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .failed(.microphoneDenied) }
        #expect(controller.status == .failed(.microphoneDenied))
        #expect(engine.startCount == 1)
        #expect(sleeper.recorded.isEmpty)

        controller.start()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
    }

    @Test func transientFailuresRetryWithGrowingDelays() async {
        let engine = FakeEngine([.fail(.engineFailed("a")), .fail(.engineFailed("b")), .fail(.engineFailed("c")), .stream])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(engine.startCount == 4)
        #expect(sleeper.recorded == [.seconds(1), .seconds(2), .seconds(4)])
    }

    @Test func delaysStopGrowingAtThirtySeconds() async {
        let steps = Array(repeating: FakeEngine.Step.fail(.engineFailed("x")), count: 8) + [.stream]
        let engine = FakeEngine(steps)
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }
        #expect(sleeper.recorded == [1, 2, 4, 8, 16, 30, 30, 30].map { Duration.seconds($0) })
    }

    @Test func endedOrFailedStreamRestarts() async {
        let engine = FakeEngine([.stream, .stream, .stream])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }

        engine.current?.finish()
        await eventually { engine.startCount == 2 && controller.status == .listening }
        #expect(engine.startCount == 2)

        engine.current?.finish(throwing: ListeningFailure.engineFailed("boom"))
        await eventually { engine.startCount == 3 && controller.status == .listening }
        #expect(engine.startCount == 3)
        #expect(controller.status == .listening)
    }

    @Test func anEventResetsTheRetryDelay() async {
        let engine = FakeEngine([.stream, .stream, .stream])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }

        engine.current?.finish()
        await eventually { engine.startCount == 2 && controller.status == .listening }
        engine.current?.yield(.finalized("hello"))
        await Task.yield()
        engine.current?.finish()
        await eventually { engine.startCount == 3 && controller.status == .listening }
        #expect(sleeper.recorded == [.seconds(1), .seconds(1)])
    }

    @Test func pauseDuringRetryCancelsTheRetry() async {
        let engine = FakeEngine([.fail(.engineFailed("x"))])
        let controller = ListeningController(engine: engine, sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        controller.start()
        await eventually { controller.status == .reconnecting(attempt: 1) }
        #expect(controller.status == .reconnecting(attempt: 1))
        #expect(controller.isActive)

        await controller.pause()
        #expect(controller.status == .paused)
        await eventually { engine.startCount > 1 }
        #expect(engine.startCount == 1)
    }

    @Test func reportsModelDownload() async {
        let engine = FakeEngine([.downloadThenStream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        await eventually { controller.status == .downloadingModel }
        #expect(controller.status == .downloadingModel)
        engine.finishDownload()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
    }

    @Test func interruptionPausesAndResumes() async {
        let engine = FakeEngine([.stream, .stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.interruptionEnded()
        #expect(controller.status == .notStarted)

        controller.start()
        await eventually { controller.status == .listening }
        await controller.interruptionBegan()
        #expect(controller.status == .interrupted)
        #expect(engine.stopCount == 1)

        controller.interruptionEnded()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(engine.startCount == 2)
    }

    @Test func interruptionWhilePausedStaysPaused() async {
        let engine = FakeEngine([.stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        await eventually { controller.status == .listening }
        await controller.pause()
        await controller.interruptionBegan()
        controller.interruptionEnded()
        #expect(controller.status == .paused)
        #expect(engine.startCount == 1)
    }

    @Test func routeChangeRestartsOnlyWhileListening() async {
        let engine = FakeEngine([.stream, .stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        await controller.routeChanged()
        #expect(engine.startCount == 0)

        controller.start()
        await eventually { controller.status == .listening }
        await controller.routeChanged()
        await eventually { engine.startCount == 2 && controller.status == .listening }
        #expect(engine.startCount == 2)
        #expect(controller.status == .listening)
    }
}
```

- [ ] **Step 4: Run the tests to verify they fail**

Run: `swift test --package-path Packages/Listening`
Expected: the build fails with "target 'Listening' referenced in product 'Listening' is empty," because there are no sources yet.

- [ ] **Step 5: Implement the engine types and the controller**

**File: `Packages/Listening/Sources/Listening/TranscriptionEngine.swift`**
```swift
import Foundation

public enum TranscriptEvent: Equatable, Sendable {
    /// In-progress text. Each one replaces the previous volatile text. Display only.
    case volatile(String)
    /// Text the transcriber won't change again. Only this is matched.
    case finalized(String)
}

public enum EngineKind: String, Equatable, Sendable {
    case appleSpeech, appleDictation, whisper, demo

    public var displayName: String {
        switch self {
        case .appleSpeech: "Apple Speech"
        case .appleDictation: "Apple Dictation"
        case .whisper: "Whisper"
        case .demo: "Demo transcript"
        }
    }
}

public struct EngineInfo: Equatable, Sendable {
    public let kind: EngineKind
    public let locale: Locale
    public let inputName: String

    public init(kind: EngineKind, locale: Locale, inputName: String) {
        self.kind = kind
        self.locale = locale
        self.inputName = inputName
    }

    public var localeName: String {
        Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
    }
}

public enum ListeningFailure: Error, Equatable, Sendable {
    case microphoneDenied
    case modelUnavailable
    case unsupportedLocale
    case engineFailed(String)

    /// Permanent failures need the user to act; retrying on a timer won't fix them.
    public var isPermanent: Bool {
        switch self {
        case .microphoneDenied, .modelUnavailable, .unsupportedLocale: true
        case .engineFailed: false
        }
    }
}

public struct TranscriptionSession: Sendable {
    public let info: EngineInfo
    public let events: AsyncThrowingStream<TranscriptEvent, any Error>

    public init(info: EngineInfo, events: AsyncThrowingStream<TranscriptEvent, any Error>) {
        self.info = info
        self.events = events
    }
}

/// One way of turning microphone audio into text. The listening controller owns restarts.
public protocol TranscriptionEngine: AnyObject, Sendable {
    var kind: EngineKind { get }

    /// Gets permission, prepares the speech model, and starts capturing.
    /// Calls `onDownloadingModel` before a model download begins.
    /// Throws `ListeningFailure` when it can't start.
    func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession

    /// Stops capturing and finishes the current session's events. Safe to call when not started.
    func stop() async
}
```

**File: `Packages/Listening/Sources/Listening/ListeningController.swift`**
```swift
import Foundation
import Observation

public enum ListeningStatus: Equatable, Sendable {
    case notStarted
    case starting
    case downloadingModel
    case listening
    case paused
    case interrupted
    case reconnecting(attempt: Int)
    case failed(ListeningFailure)
}

/// Runs one engine: start, pause, automatic restarts with growing delays, interruptions, and route changes.
@MainActor
@Observable
public final class ListeningController {
    public static let retryDelays: [Duration] = [.seconds(1), .seconds(2), .seconds(4), .seconds(8), .seconds(16), .seconds(30)]

    public private(set) var status: ListeningStatus = .notStarted
    public private(set) var info: EngineInfo?
    public var onEvent: (TranscriptEvent) -> Void = { _ in }

    public let engine: any TranscriptionEngine
    private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0

    public init(
        engine: any TranscriptionEngine,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.engine = engine
        self.sleep = sleep
    }

    /// True while the controller is trying to listen (including starting and reconnecting).
    public var isActive: Bool {
        switch status {
        case .starting, .downloadingModel, .listening, .reconnecting: true
        case .notStarted, .paused, .interrupted, .failed: false
        }
    }

    /// Starts, resumes after a pause, or retries after a failure. Does nothing if already active.
    public func start() {
        guard runTask == nil else { return }
        generation += 1
        let current = generation
        status = .starting
        runTask = Task { await run(generation: current) }
    }

    public func pause() async {
        await halt(to: .paused)
    }

    public func interruptionBegan() async {
        guard isActive else { return }
        await halt(to: .interrupted)
    }

    public func interruptionEnded() {
        guard status == .interrupted else { return }
        start()
    }

    /// A microphone was connected or disconnected: restart on the new input.
    public func routeChanged() async {
        guard status == .listening else { return }
        await halt(to: .starting)
        start()
    }

    private func halt(to newStatus: ListeningStatus) async {
        generation += 1
        runTask?.cancel()
        runTask = nil
        status = newStatus
        await engine.stop()
    }

    private func run(generation current: Int) async {
        var attempt = 0
        while current == generation {
            do {
                let session = try await engine.start(onDownloadingModel: { [weak self] in
                    guard let self, current == self.generation else { return }
                    self.status = .downloadingModel
                })
                guard current == generation else { return }
                info = session.info
                status = .listening
                for try await event in session.events {
                    guard current == generation else { return }
                    attempt = 0
                    onEvent(event)
                }
            } catch let failure as ListeningFailure where failure.isPermanent {
                guard current == generation else { return }
                runTask = nil
                status = .failed(failure)
                await engine.stop()
                return
            } catch {
                // Any other error ends this session; fall through to a restart.
            }
            guard current == generation else { return }
            await engine.stop()
            attempt += 1
            status = .reconnecting(attempt: attempt)
            do {
                try await sleep(Self.retryDelays[min(attempt, Self.retryDelays.count) - 1])
            } catch {
                return
            }
        }
    }
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `swift test --package-path Packages/Listening`
Expected: 13 tests pass. Run it three more times; the tests must pass every time. If one fails only sometimes, stop and report it with the failing test's name. Don't retry until it passes, and don't loosen the test.

- [ ] **Step 7: Commit**

```bash
git add Packages/Listening
git commit -m "Add Listening package and controller"
```

### Task 2: Demo engine

**Files:**
- Create: `Packages/Listening/Sources/Listening/ScriptedEngine.swift`
- Test: `Packages/Listening/Tests/ListeningTests/ScriptedEngineTests.swift`

**Interfaces:**
- Produces: `ScriptedEngine(lines:wordDelay:linePause:)`, kind `.demo`. It replays the lines forever: each word as cumulative volatile text, then the finalized line. `stop()` ends the stream.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/Listening/Tests/ListeningTests/ScriptedEngineTests.swift`**
```swift
import Foundation
@testable import Listening
import Testing

struct ScriptedEngineTests {
    @Test func replaysWordsOneAtATimeThenTheFinishedLine() async throws {
        let engine = ScriptedEngine(lines: ["cast fireball"], wordDelay: .milliseconds(1), linePause: .milliseconds(1))
        let session = try await engine.start(onDownloadingModel: {})
        var events: [TranscriptEvent] = []
        for try await event in session.events {
            events.append(event)
            if events.count == 4 { break }
        }
        #expect(events == [.volatile("cast"), .volatile("cast fireball"), .finalized("cast fireball"), .volatile("cast")])
        #expect(session.info.kind == .demo)
        #expect(session.info.inputName == "Scripted lines")
        await engine.stop()
    }

    @Test func stopEndsTheStream() async throws {
        let engine = ScriptedEngine(lines: ["one two three"], wordDelay: .seconds(60), linePause: .seconds(60))
        let session = try await engine.start(onDownloadingModel: {})
        await engine.stop()
        var events: [TranscriptEvent] = []
        for try await event in session.events { events.append(event) }
        #expect(events.count <= 1)
    }

    @Test func noLinesEndsAtOnce() async throws {
        let session = try await ScriptedEngine(lines: []).start(onDownloadingModel: {})
        var count = 0
        for try await _ in session.events { count += 1 }
        #expect(count == 0)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/Listening`
Expected: the build fails with "cannot find 'ScriptedEngine' in scope."

- [ ] **Step 3: Implement the engine**

**File: `Packages/Listening/Sources/Listening/ScriptedEngine.swift`**
```swift
import Foundation
import Synchronization

/// Replays fixed lines as if they were heard: words appear one at a time as volatile text,
/// then the whole line is finalized. Used for the demo mode and UI tests; it never touches the microphone.
public final class ScriptedEngine: TranscriptionEngine {
    public let kind = EngineKind.demo
    private let lines: [String]
    private let wordDelay: Duration
    private let linePause: Duration
    private let task = Mutex<Task<Void, Never>?>(nil)

    public init(lines: [String], wordDelay: Duration = .milliseconds(250), linePause: Duration = .seconds(2)) {
        self.lines = lines
        self.wordDelay = wordDelay
        self.linePause = linePause
    }

    public func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        let (events, continuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        let lines = lines, wordDelay = wordDelay, linePause = linePause
        let newTask = Task {
            do {
                while !lines.isEmpty {
                    for line in lines {
                        var words: [Substring] = []
                        for word in line.split(separator: " ") {
                            words.append(word)
                            continuation.yield(.volatile(words.joined(separator: " ")))
                            try await Task.sleep(for: wordDelay)
                        }
                        continuation.yield(.finalized(line))
                        try await Task.sleep(for: linePause)
                    }
                }
            } catch {}
            continuation.finish()
        }
        continuation.onTermination = { _ in newTask.cancel() }
        task.withLock { $0?.cancel(); $0 = newTask }
        return TranscriptionSession(info: EngineInfo(kind: kind, locale: Locale(identifier: "en-US"), inputName: "Scripted lines"), events: events)
    }

    public func stop() async {
        task.withLock { $0?.cancel(); $0 = nil }
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/Listening`
Expected: 16 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/Listening
git commit -m "Add scripted demo engine"
```

### Task 3: Apple speech engine and audio session

These need a microphone and the speech model, so they have no unit tests. Task 8 checks them on the iPad.

**Files:**
- Create: `Packages/Listening/Sources/Listening/AudioInput.swift`
- Create: `Packages/Listening/Sources/Listening/AppleSpeechEngine.swift`
- Create: `Packages/Listening/Sources/Listening/AudioSessionMonitor.swift`

**Interfaces:**
- Produces:
  - `AppleSpeechEngine(kind:locale:contextualStrings:)`, an actor.
  - `AppleSpeechEngine.preferred(locale:contextualStrings:)`, which picks Speech when available and Dictation otherwise.
  - `AudioSessionMonitor.run(for: ListeningController) async`, which runs until cancelled.
  - `AudioInput` and `BufferConverter` are internal.

- [ ] **Step 1: Add audio input and conversion**

**File: `Packages/Listening/Sources/Listening/AudioInput.swift`**
```swift
import AVFoundation

/// The audio session setup and input-route details. On macOS there is no audio session to configure.
enum AudioInput {
    static func requestMicrophone() async throws {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return
        case .denied:
            throw ListeningFailure.microphoneDenied
        default:
            guard await AVAudioApplication.requestRecordPermission() else { throw ListeningFailure.microphoneDenied }
        }
    }

    static func activateSession() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP, .mixWithOthers])
        try session.setActive(true)
        #endif
    }

    static func deactivateSession() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    static var currentInputName: String {
        #if os(iOS)
        guard let input = AVAudioSession.sharedInstance().currentRoute.inputs.first else { return "No input" }
        return input.portType == .builtInMic ? "iPad microphone" : input.portName
        #else
        return "Default input"
        #endif
    }
}

/// Converts microphone buffers to the analyzer's format. Only ever used from the audio tap's thread.
final class BufferConverter: @unchecked Sendable {
    private let converter: AVAudioConverter?
    private let outputFormat: AVAudioFormat

    init(from inputFormat: AVAudioFormat, to outputFormat: AVAudioFormat) {
        self.outputFormat = outputFormat
        self.converter = inputFormat == outputFormat ? nil : AVAudioConverter(from: inputFormat, to: outputFormat)
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let converter else { return buffer }
        let ratio = outputFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up))
        guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: max(capacity, 1)) else { return nil }
        nonisolated(unsafe) var consumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            if consumed {
                inputStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            inputStatus.pointee = .haveData
            return buffer
        }
        guard status != .error, error == nil, output.frameLength > 0 else { return nil }
        return output
    }
}
```

- [ ] **Step 2: Add the engine**

The results task starts before the analyzer so no early result is missed. Dictation gets contextual strings; `SpeechTranscriber` doesn't take them.

**File: `Packages/Listening/Sources/Listening/AppleSpeechEngine.swift`**
```swift
import AVFoundation
import Speech

/// On-device transcription with `SpeechTranscriber`, or `DictationTranscriber` where that isn't available.
public actor AppleSpeechEngine: TranscriptionEngine {
    public nonisolated let kind: EngineKind
    private let requestedLocale: Locale
    private let contextualStrings: [String]

    private var audioEngine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var eventContinuation: AsyncThrowingStream<TranscriptEvent, any Error>.Continuation?
    private var resultsTask: Task<Void, Never>?

    /// `contextualStrings` are vocabulary hints. Only `DictationTranscriber` uses them (up to 100).
    public init(kind: EngineKind, locale: Locale = .current, contextualStrings: [String] = []) {
        precondition(kind == .appleSpeech || kind == .appleDictation, "AppleSpeechEngine runs Apple Speech or Apple Dictation")
        self.kind = kind
        self.requestedLocale = locale
        self.contextualStrings = Array(contextualStrings.prefix(100))
    }

    /// Apple Speech when the device supports it, otherwise Apple Dictation.
    public static func preferred(locale: Locale = .current, contextualStrings: [String] = []) -> AppleSpeechEngine {
        AppleSpeechEngine(kind: SpeechTranscriber.isAvailable ? .appleSpeech : .appleDictation, locale: locale, contextualStrings: contextualStrings)
    }

    public func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        stopNow()
        try await AudioInput.requestMicrophone()

        let module: any SpeechModule
        let locale: Locale
        let (events, eventContinuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        switch kind {
        case .appleSpeech:
            guard let supported = await SpeechTranscriber.supportedLocale(equivalentTo: requestedLocale) else { throw ListeningFailure.unsupportedLocale }
            let transcriber = SpeechTranscriber(locale: supported, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
            module = transcriber
            locale = supported
            resultsTask = Self.forward(transcriber.results, to: eventContinuation) { (String($0.text.characters), $0.isFinal) }
        default:
            guard let supported = await DictationTranscriber.supportedLocale(equivalentTo: requestedLocale) else { throw ListeningFailure.unsupportedLocale }
            let transcriber = DictationTranscriber(
                locale: supported,
                contentHints: [.farField],
                transcriptionOptions: [.punctuation],
                reportingOptions: [.volatileResults, .frequentFinalization],
                attributeOptions: []
            )
            module = transcriber
            locale = supported
            resultsTask = Self.forward(transcriber.results, to: eventContinuation) { (String($0.text.characters), $0.isFinal) }
        }
        self.eventContinuation = eventContinuation

        do {
            // `assetInstallationRequest` can return a request even when the model is installed (seen with
            // DictationTranscriber on an iPad 9th gen), so only ask for one when the status says it's needed.
            if await AssetInventory.status(forModules: [module]) != .installed,
               let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
                await onDownloadingModel()
                try await request.downloadAndInstall()
            }
        } catch {
            stopNow()
            throw ListeningFailure.modelUnavailable
        }

        do {
            try AudioInput.activateSession()
            let audioEngine = AVAudioEngine()
            let inputNode = audioEngine.inputNode
            let inputFormat = inputNode.outputFormat(forBus: 0)
            guard inputFormat.sampleRate > 0,
                  let analyzerFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module], considering: inputFormat)
            else { throw ListeningFailure.engineFailed("No usable microphone input") }

            let converter = BufferConverter(from: inputFormat, to: analyzerFormat)
            let (inputSequence, inputContinuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
            inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { buffer, _ in
                if let converted = converter.convert(buffer) {
                    inputContinuation.yield(AnalyzerInput(buffer: converted))
                }
            }

            let analyzer = SpeechAnalyzer(modules: [module])
            if kind == .appleDictation, !contextualStrings.isEmpty {
                let context = AnalysisContext()
                context.contextualStrings[.general] = contextualStrings
                try await analyzer.setContext(context)
            }
            try await analyzer.prepareToAnalyze(in: analyzerFormat)
            audioEngine.prepare()
            try audioEngine.start()
            try await analyzer.start(inputSequence: inputSequence)

            self.audioEngine = audioEngine
            self.analyzer = analyzer
            self.inputContinuation = inputContinuation
        } catch let failure as ListeningFailure {
            stopNow()
            throw failure
        } catch {
            stopNow()
            throw ListeningFailure.engineFailed(error.localizedDescription)
        }

        return TranscriptionSession(info: EngineInfo(kind: kind, locale: locale, inputName: AudioInput.currentInputName), events: events)
    }

    public func stop() async {
        let analyzer = self.analyzer
        stopNow()
        await analyzer?.cancelAndFinishNow()
    }

    private func stopNow() {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        inputContinuation?.finish()
        inputContinuation = nil
        resultsTask?.cancel()
        resultsTask = nil
        eventContinuation?.finish()
        eventContinuation = nil
        analyzer = nil
        AudioInput.deactivateSession()
    }

    private static func forward<Results: AsyncSequence & Sendable>(
        _ results: Results,
        to continuation: AsyncThrowingStream<TranscriptEvent, any Error>.Continuation,
        read: @escaping @Sendable (Results.Element) -> (text: String, isFinal: Bool)
    ) -> Task<Void, Never> {
        Task {
            do {
                for try await result in results {
                    let (raw, isFinal) = read(result)
                    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    if isFinal {
                        if !text.isEmpty { continuation.yield(.finalized(text)) }
                    } else {
                        continuation.yield(.volatile(text))
                    }
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }
}
```

- [ ] **Step 3: Add the session monitor**

On iOS 27 the notification names are deprecated, but this is fine because the deployment target is 26.0.

**File: `Packages/Listening/Sources/Listening/AudioSessionMonitor.swift`**
```swift
import AVFoundation

/// Forwards audio interruptions (calls, Siri) and microphone connects and disconnects to the controller.
/// Does nothing on macOS, which has no audio session.
@MainActor
public enum AudioSessionMonitor {
    /// Runs until the calling task is cancelled.
    public static func run(for controller: ListeningController) async {
        #if os(iOS)
        async let interruptions: Void = watchInterruptions(controller)
        async let routes: Void = watchRouteChanges(controller)
        _ = await (interruptions, routes)
        #endif
    }

    #if os(iOS)
    private static func watchInterruptions(_ controller: ListeningController) async {
        let types = NotificationCenter.default.notifications(named: AVAudioSession.interruptionNotification)
            .map { $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt }
        for await raw in types {
            switch raw.flatMap(AVAudioSession.InterruptionType.init) {
            case .began: await controller.interruptionBegan()
            case .ended: controller.interruptionEnded()
            default: break
            }
        }
    }

    private static func watchRouteChanges(_ controller: ListeningController) async {
        let reasons = NotificationCenter.default.notifications(named: AVAudioSession.routeChangeNotification)
            .map { $0.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt }
        for await raw in reasons {
            switch raw.flatMap(AVAudioSession.RouteChangeReason.init) {
            case .newDeviceAvailable, .oldDeviceUnavailable: await controller.routeChanged()
            default: break
            }
        }
    }
    #endif
}
```

- [ ] **Step 4: Build for the Mac and for iOS**

Run: `swift test --package-path Packages/Listening 2>&1 | tail -2`
Expected: 16 tests pass.

Run: `(cd Packages/Listening && xcodebuild -scheme Listening -destination 'generic/platform=iOS' build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)")`
Expected: only "** BUILD SUCCEEDED **". Treat any warning as a failure, and stop and report it.

- [ ] **Step 5: Commit**

```bash
git add Packages/Listening
git commit -m "Add Apple speech engine and audio session"
```

### Task 4: App package, content library, and strip words

**Files:**
- Create: `Packages/RulesLawyerApp/Package.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/ListeningPresentation.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/Fixtures.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/StripWordsTests.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/ListeningPresentationTests.swift`

**Interfaces:**
- Consumes: `Pack`, `Entry`, `TermKey`, `PackValidator`, `DisplaySizeResolver`, `MatchableTerm`, `PhraseIndex`, `ProcessedSegment`, `Highlight`, `TranscriptBuffer.Line`, and `ListeningStatus`.
- Produces:
  - `ContentLibrary(packs:)`. The first pack wins when two packs share a term key. It has `index`, `entry(for:)`, and `entries(for:)` (sorted), and `static bundled(at:)` validates the pack.
  - `StripStyle`, `StripRun`, `StripWord`, and `StripWords.build(lines:volatile:)`.
  - `IndicatorState(status:feedFrozen:)`, `StatusMessage.text(for:)`, and `ListeningAction(status:)` with `title`.

- [ ] **Step 1: Create the manifest**

The `AppUI` target is added in Task 6.

**File: `Packages/RulesLawyerApp/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerApp",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "LiveSession", targets: ["LiveSession"]),
    ],
    dependencies: [
        .package(path: "../RulesLawyerCore"),
        .package(path: "../Listening"),
    ],
    targets: [
        .target(
            name: "LiveSession",
            dependencies: [
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
            ]
        ),
        .testTarget(
            name: "LiveSessionTests",
            dependencies: [
                "LiveSession",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
            ]
        ),
    ]
)
```

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/Fixtures.swift`**
```swift
import Foundation
import RulesContent
@testable import LiveSession

enum Fixtures {
    static let fireball = TermKey(category: .spell, name: "Fireball")
    static let eldritchBlast = TermKey(category: .spell, name: "Eldritch Blast")
    static let lightSpell = TermKey(category: .spell, name: "Light")
    static let stunned = TermKey(category: .condition, name: "Stunned")

    static let pack = Pack(id: "test", name: "Test", version: 1, ruleset: "5e-2014", entries: [
        Entry(id: "fireball", name: "Fireball", category: .spell, body: "Boom.", displaySize: .card),
        Entry(id: "eldritch-blast", name: "Eldritch Blast", category: .spell, body: "Zap.", aliases: ["eldridge blast"], displaySize: .card),
        Entry(id: "light", name: "Light", category: .spell, body: "Glow.", displaySize: .chip),
        Entry(id: "stunned", name: "Stunned", category: .condition, body: "Dazed.", displaySize: .card),
    ])

    static let library = ContentLibrary(packs: [pack])

    static let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    static var bundledPackURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../../../content/srd-5.1.json")
            .standardizedFileURL
    }
}

/// A clock the tests move by hand.
@MainActor
final class TestClock {
    var now = Fixtures.start

    func advance(_ seconds: TimeInterval) {
        now += seconds
    }
}
```

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/StripWordsTests.swift`**
```swift
import Feed
import Foundation
import RulesContent
import TermMatcher
import Testing
@testable import LiveSession

@Suite struct StripWordsTests {
    func line(_ text: String, at: Date = Fixtures.start) -> TranscriptBuffer.Line {
        var engine = DetectionEngine(index: Fixtures.library.index)
        var buffer = TranscriptBuffer()
        buffer.append(engine.process(text, at: at), at: at)
        return buffer.lines[0]
    }

    @Test func highlightsSplitOffPunctuation() {
        let words = StripWords.build(lines: [line("Then I cast fireball, an Eldridge blast.")], volatile: nil)
        #expect(words.map(\.text) == ["Then", "I", "cast", "fireball,", "an", "Eldridge", "blast."])
        #expect(words[0].runs == [StripRun("Then")])
        #expect(words[3].runs == [StripRun("fireball", .card(.spell), keys: [Fixtures.fireball]), StripRun(",")])
        #expect(words[5].runs == [StripRun("Eldridge", .card(.spell), keys: [Fixtures.eldritchBlast])])
        #expect(words[6].runs == [StripRun("blast", .card(.spell), keys: [Fixtures.eldritchBlast]), StripRun(".")])
    }

    @Test func wakePhraseAndAskedTermHaveTheirOwnStyles() {
        let words = StripWords.build(lines: [line("Rules, lawyer, look up the light spell.")], volatile: nil)
        #expect(words.map(\.runs) == [
            [StripRun("Rules,", .wake)],
            [StripRun("lawyer", .wake), StripRun(",")],
            [StripRun("look")],
            [StripRun("up")],
            [StripRun("the")],
            [StripRun("light", .asked, keys: [Fixtures.lightSpell])],
            [StripRun("spell.")],
        ])
    }

    @Test func chipMatchesUseTheChipStyle() {
        let words = StripWords.build(lines: [line("I need some light here")], volatile: nil)
        #expect(words[3].runs == [StripRun("light", .chip, keys: [Fixtures.lightSpell])])
    }

    @Test func unmatchedTextIsPlain() {
        let words = StripWords.build(lines: [line("I cast vein on the rug.")], volatile: nil)
        #expect(words.allSatisfy { $0.runs.count == 1 && $0.runs[0].style == .plain })
    }

    @Test func volatileTextComesLastAndIsDimmed() {
        let words = StripWords.build(lines: [line("Fireball!")], volatile: "and then  the")
        #expect(words.map(\.text) == ["Fireball!", "and", "then", "the"])
        #expect(words.dropFirst().allSatisfy { $0.runs == [StripRun($0.text, .volatile)] })
        #expect(words.dropFirst().map(\.id) == ["volatile/0", "volatile/1", "volatile/2"])
    }

    @Test func idsAreUniqueEvenForLinesWithTheSameTime() {
        let words = StripWords.build(lines: [line("one two"), line("one two"), line("three", at: Fixtures.start + 1)], volatile: "four")
        #expect(Set(words.map(\.id)).count == words.count)
    }
}
```

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/ListeningPresentationTests.swift`**
```swift
import Listening
import Testing
@testable import LiveSession

@Suite struct ListeningPresentationTests {
    @Test func indicatorStates() {
        #expect(IndicatorState(status: .notStarted, feedFrozen: false) == .off)
        #expect(IndicatorState(status: .paused, feedFrozen: true) == .off)
        #expect(IndicatorState(status: .interrupted, feedFrozen: false) == .off)
        #expect(IndicatorState(status: .starting, feedFrozen: false) == .working)
        #expect(IndicatorState(status: .downloadingModel, feedFrozen: false) == .working)
        #expect(IndicatorState(status: .listening, feedFrozen: false) == .listening)
        #expect(IndicatorState(status: .listening, feedFrozen: true) == .held)
        #expect(IndicatorState(status: .reconnecting(attempt: 2), feedFrozen: false) == .working)
        #expect(IndicatorState(status: .reconnecting(attempt: 3), feedFrozen: false) == .problem)
        #expect(IndicatorState(status: .failed(.microphoneDenied), feedFrozen: false) == .problem)
    }

    @Test func statusMessagesMatchTheSpec() {
        #expect(StatusMessage.text(for: .listening) == nil)
        #expect(StatusMessage.text(for: .notStarted) == "Not listening. Tap Start listening.")
        #expect(StatusMessage.text(for: .paused) == "Paused")
        #expect(StatusMessage.text(for: .failed(.microphoneDenied)) == "Not listening: microphone permission is off")
        #expect(StatusMessage.text(for: .failed(.modelUnavailable)) == "Not listening: speech model unavailable")
        #expect(StatusMessage.text(for: .reconnecting(attempt: 1)) == "Reconnecting…")
    }

    @Test func listeningActionFollowsStatus() {
        #expect(ListeningAction(status: .notStarted) == .start)
        #expect(ListeningAction(status: .listening) == .pause)
        #expect(ListeningAction(status: .reconnecting(attempt: 4)) == .pause)
        #expect(ListeningAction(status: .paused) == .resume)
        #expect(ListeningAction(status: .interrupted) == .resume)
        #expect(ListeningAction(status: .failed(.microphoneDenied)) == .retry)
        #expect(ListeningAction.start.title == "Start listening")
    }

    @Test func engineNames() {
        #expect(EngineKind.appleSpeech.displayName == "Apple Speech")
        #expect(EngineKind.appleDictation.displayName == "Apple Dictation")
        #expect(EngineKind.whisper.displayName == "Whisper")
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "target 'LiveSession' referenced in product 'LiveSession' is empty," because there are no sources yet.

- [ ] **Step 4: Implement the library, the strip words, and the presentation**

**File: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
```swift
import Foundation
import RulesContent
import TermMatcher

/// The enabled content and the phrase index built from it. Until pack storage exists, it's just the bundled pack.
public struct ContentLibrary: Sendable {
    public let packs: [Pack]
    public let index: PhraseIndex
    private let entriesByKey: [TermKey: Entry]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    public init(packs: [Pack]) {
        var entries: [TermKey: Entry] = [:]
        for pack in packs {
            for entry in pack.entries where entries[entry.termKey] == nil {
                entries[entry.termKey] = entry
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        self.packs = packs
        self.entriesByKey = entries
        self.index = PhraseIndex(terms: entries.values.map { MatchableTerm.from($0, displaySize: resolver.resolve($0)) })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
        let pack = try PackValidator.validate(Data(contentsOf: url)).get()
        return ContentLibrary(packs: [pack])
    }

    public func entry(for key: TermKey) -> Entry? {
        entriesByKey[key]
    }

    /// Entries for every term in a feed item, sorted by category and name.
    public func entries(for keys: Set<TermKey>) -> [Entry] {
        keys.sorted().compactMap { entriesByKey[$0] }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift`**
```swift
import Feed
import Foundation
import RulesContent
import TermMatcher

public enum StripStyle: Equatable, Sendable {
    case plain
    case card(TermCategory)
    case chip
    case wake
    case asked
    case volatile
}

public struct StripRun: Equatable, Sendable {
    public let text: String
    public let style: StripStyle
    /// The highlighted item's terms. Empty for plain, wake, and volatile text.
    public let keys: Set<TermKey>

    public init(_ text: String, _ style: StripStyle = .plain, keys: Set<TermKey> = []) {
        self.text = text
        self.style = style
        self.keys = keys
    }
}

/// One whitespace-separated word. It's split into runs where a highlight starts or ends inside it,
/// so "fireball," underlines "fireball" but not the comma.
public struct StripWord: Equatable, Identifiable, Sendable {
    public let id: String
    public let runs: [StripRun]

    public init(id: String, runs: [StripRun]) {
        self.id = id
        self.runs = runs
    }

    public var text: String { runs.map(\.text).joined() }
}

public enum StripWords {
    /// Finalized lines in order, then the volatile line, as a flat list of words for the strip to wrap.
    public static func build(lines: [TranscriptBuffer.Line], volatile: String?) -> [StripWord] {
        var words: [StripWord] = []
        var previousAt: Date?
        var sameTimeCount = 0
        for line in lines {
            sameTimeCount = line.at == previousAt ? sameTimeCount + 1 : 0
            previousAt = line.at
            let prefix = "\(line.at.timeIntervalSinceReferenceDate)/\(sameTimeCount)"
            for (index, runs) in wordRuns(in: line.segment).enumerated() {
                words.append(StripWord(id: "\(prefix)/\(index)", runs: runs))
            }
        }
        if let volatile {
            for (index, word) in volatile.split(whereSeparator: \.isWhitespace).enumerated() {
                words.append(StripWord(id: "volatile/\(index)", runs: [StripRun(String(word), .volatile)]))
            }
        }
        return words
    }

    static func wordRuns(in segment: ProcessedSegment) -> [[StripRun]] {
        let text = segment.text
        var result: [[StripRun]] = []
        var start: String.Index?
        var index = text.startIndex
        while index <= text.endIndex {
            let atBreak = index == text.endIndex || text[index].isWhitespace
            if atBreak, let wordStart = start {
                result.append(runs(in: wordStart..<index, of: segment))
                start = nil
            } else if !atBreak, start == nil {
                start = index
            }
            guard index < text.endIndex else { break }
            index = text.index(after: index)
        }
        return result
    }

    private static func runs(in word: Range<String.Index>, of segment: ProcessedSegment) -> [StripRun] {
        var cuts = Set([word.lowerBound, word.upperBound])
        for highlight in segment.highlights {
            for bound in [highlight.range.lowerBound, highlight.range.upperBound] where word.contains(bound) {
                cuts.insert(bound)
            }
        }
        let sorted = cuts.sorted()
        return zip(sorted, sorted.dropFirst()).map { lower, upper in
            let text = String(segment.text[lower..<upper])
            guard let highlight = segment.highlights.first(where: { $0.range.contains(lower) }) else {
                return StripRun(text)
            }
            return StripRun(text, style(for: highlight), keys: highlight.keys)
        }
    }

    private static func style(for highlight: Highlight) -> StripStyle {
        switch highlight.kind {
        case .card: .card(highlight.keys.min()?.category ?? .other)
        case .chip: .chip
        case .wake: .wake
        case .asked: .asked
        }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/ListeningPresentation.swift`**
```swift
import Listening

/// What the listening indicator in the top bar shows.
public enum IndicatorState: Equatable, Sendable {
    /// Grey: not started, paused, or interrupted.
    case off
    /// Dim green: starting, downloading the model, or a first few restarts.
    case working
    /// Green.
    case listening
    /// Gold: listening, with the feed held.
    case held
    /// Red: needs attention.
    case problem

    public static let problemAfterAttempts = 3

    public init(status: ListeningStatus, feedFrozen: Bool) {
        switch status {
        case .notStarted, .paused, .interrupted: self = .off
        case .starting, .downloadingModel: self = .working
        case .reconnecting(let attempt): self = attempt >= Self.problemAfterAttempts ? .problem : .working
        case .listening: self = feedFrozen ? .held : .listening
        case .failed: self = .problem
        }
    }
}

/// The plain-language line the strip shows when it isn't listening. `nil` while listening.
public enum StatusMessage {
    public static func text(for status: ListeningStatus) -> String? {
        switch status {
        case .listening: nil
        case .notStarted: "Not listening. Tap Start listening."
        case .starting: "Starting…"
        case .downloadingModel: "Downloading the speech model…"
        case .paused: "Paused"
        case .interrupted: "Paused while another app uses audio"
        case .reconnecting: "Reconnecting…"
        case .failed(.microphoneDenied): "Not listening: microphone permission is off"
        case .failed(.modelUnavailable): "Not listening: speech model unavailable"
        case .failed(.unsupportedLocale): "Not listening: this language isn't supported"
        case .failed(.engineFailed): "Not listening: transcription stopped"
        }
    }
}

/// The main listening button in the top bar.
public enum ListeningAction: Equatable, Sendable {
    case start, pause, resume, retry

    public init(status: ListeningStatus) {
        switch status {
        case .notStarted: self = .start
        case .starting, .downloadingModel, .listening, .reconnecting: self = .pause
        case .paused, .interrupted: self = .resume
        case .failed: self = .retry
        }
    }

    public var title: String {
        switch self {
        case .start: "Start listening"
        case .pause: "Pause"
        case .resume: "Resume"
        case .retry: "Try again"
        }
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: 10 tests pass.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add content library and strip words"
```

### Task 5: Session model and demo script

**Files:**
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/DemoScript.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/SpeechHints.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/SessionModelTests.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/BundledPackPipelineTests.swift`

**Interfaces:**
- Consumes: `DetectionEngine`, `FeedModel`, `TranscriptBuffer`, `ListeningController`, and `ContentLibrary`.
- Produces:
  - `@MainActor @Observable SessionModel(library:engine:now:sleep:)`.
  - Properties: `feed`, `transcript`, `listening`, `library`, `stripWords`, `statusMessage`, `indicator`, and `engineKind`.
  - Methods: `handle(_:)`, `tick()`, `performListeningAction()`, `select(_:)`, `selectHighlight(_:)`, `touch()`, and `showNew()`.
  - `DemoScript.lines` and `SpeechHints.contextualStrings`.

- [ ] **Step 1: Write the failing tests**

`BundledPackPipelineTests` runs the demo script through the real SRD pack. It pins down what the demo shows: fuzzy "Eldridge blast", "concentrating" as Concentration, the voice commands, and the "Couldn't find" line.

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/SessionModelTests.swift`**
```swift
import Feed
import Foundation
import Listening
import RulesContent
import Synchronization
import Testing
@testable import LiveSession

/// An engine whose single stream the test drives.
final class DrivenEngine: TranscriptionEngine {
    let kind = EngineKind.appleSpeech
    private let continuation = Mutex<AsyncThrowingStream<TranscriptEvent, any Error>.Continuation?>(nil)

    func send(_ event: TranscriptEvent) {
        continuation.withLock { _ = $0?.yield(event) }
    }

    func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        let (events, continuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        self.continuation.withLock { $0 = continuation }
        return TranscriptionSession(info: EngineInfo(kind: .appleDictation, locale: Locale(identifier: "en-US"), inputName: "Test mic"), events: events)
    }

    func stop() async {
        continuation.withLock { $0?.finish(); $0 = nil }
    }
}

@MainActor
func eventually(_ condition: () -> Bool) async {
    for _ in 0..<10_000 where !condition() {
        await Task.yield()
    }
}

@MainActor
@Suite struct SessionModelTests {
    let clock = TestClock()
    let engine = DrivenEngine()

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: engine, now: { [clock] in clock.now }, sleep: { _ in })
    }

    @Test func finalizedTextReachesTheFeedAndTheStrip() {
        let session = makeSession()
        session.handle(.finalized("I cast fireball"))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.transcript.lines.map(\.segment.text) == ["I cast fireball"])
        #expect(session.transcript.lines[0].at == Fixtures.start)
    }

    @Test func voiceCommandSurfacesAsAsked() {
        let session = makeSession()
        session.handle(.finalized("Rules lawyer, look up the stunned condition."))
        #expect(session.feed.heard.first?.id == .terms([Fixtures.stunned]))
        #expect(session.feed.heard.first?.origin == .asked)
    }

    @Test func eventsFromTheEngineFlowThrough() async {
        let session = makeSession()
        #expect(session.engineKind == .appleSpeech)
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        #expect(session.engineKind == .appleDictation)
        #expect(session.statusMessage == nil)

        engine.send(.volatile("I cast"))
        await eventually { session.transcript.volatile != nil }
        #expect(session.stripWords.map(\.text) == ["I", "cast"])

        engine.send(.finalized("I cast fireball"))
        await eventually { !session.transcript.lines.isEmpty }
        #expect(session.transcript.volatile == nil)
        #expect(session.stripWords.map(\.text) == ["I", "cast", "fireball"])
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
    }

    @Test func volatileTextIsHiddenUnlessListening() {
        let session = makeSession()
        session.handle(.volatile("half a sentence"))
        #expect(session.stripWords.isEmpty)
        #expect(session.statusMessage == "Not listening. Tap Start listening.")
    }

    @Test func pausingClearsVolatileText() async {
        let session = makeSession()
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        engine.send(.volatile("half a"))
        await eventually { session.transcript.volatile != nil }

        await session.performListeningAction()
        #expect(session.listening.status == .paused)
        #expect(session.transcript.volatile == nil)
        #expect(session.statusMessage == "Paused")
    }

    @Test func tappingAHighlightSelectsAndHoldsTheFeed() async {
        let session = makeSession()
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        session.handle(.finalized("Fireball and stunned"))

        session.selectHighlight([Fixtures.fireball])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.feed.isFrozen)
        #expect(session.indicator == .held)

        session.selectHighlight([])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
    }

    @Test func tickResumesTheFeedAndPrunesTheStrip() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.touch()
        #expect(session.feed.isFrozen)

        clock.advance(20)
        session.tick()
        #expect(session.feed.isFrozen == false)
        #expect(session.transcript.lines.count == 1)

        clock.advance(41)
        session.tick()
        #expect(session.transcript.lines.isEmpty)
    }

    @Test func heldFeedQueuesNewTermsButTheStripKeepsMoving() {
        let session = makeSession()
        session.touch()
        session.handle(.finalized("I cast fireball"))
        #expect(session.feed.heard.isEmpty)
        #expect(session.feed.newCount == 1)
        #expect(session.transcript.lines.count == 1)

        session.showNew()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
    }
}
```

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/BundledPackPipelineTests.swift`**
```swift
import Feed
import Foundation
import Listening
import RulesContent
import TermMatcher
import Testing
@testable import LiveSession

/// The demo script through the real SRD pack, matcher, and feed: the spec's end-to-end pipeline test.
@MainActor
@Suite struct BundledPackPipelineTests {
    @Test func demoScriptThroughTheSRDPack() throws {
        let library = try ContentLibrary.bundled(at: Fixtures.bundledPackURL)
        let clock = TestClock()
        let session = SessionModel(library: library, engine: DrivenEngine(), now: { [clock] in clock.now }, sleep: { _ in })
        var detections: [[String]] = []
        for line in DemoScript.lines {
            session.handle(.finalized(line))
            let segment = try #require(session.transcript.lines.last?.segment)
            detections.append(segment.detections.map(describe))
            clock.advance(5)
        }

        #expect(detections == [
            ["heard chip action:dash", "heard card weapon:longsword"],
            ["heard card action:grapple+condition:grappled", "heard chip rule:advantage and disadvantage", "heard chip action:attack"],
            ["asked condition:stunned"],
            ["heard card spell:fireball", "heard card spell:eldritch blast"],
            ["heard chip action:dodge", "heard chip rule:bonus action"],
            [],
            ["asked action:dash"],
            ["heard card rule:concentration", "heard card spell:hold person"],
            ["notFound toll the dead spell"],
        ])
        #expect(session.feed.heard.first?.id == .notFound("toll the dead spell"))
        #expect(session.feed.selection == .notFound("toll the dead spell"))
    }

    @Test func bundledEntriesAreReachableByKey() throws {
        let library = try ContentLibrary.bundled(at: Fixtures.bundledPackURL)
        let fireball = try #require(library.entry(for: TermKey(category: .spell, name: "Fireball")))
        #expect(fireball.subtitle == "3rd-level evocation")
        let grapple = library.entries(for: [TermKey(category: .condition, name: "Grappled"), TermKey(category: .action, name: "Grapple")])
        #expect(grapple.map(\.name) == ["Grapple", "Grappled"])
    }

    func describe(_ detection: Detection) -> String {
        switch detection {
        case .heard(let keys, let size): "heard \(size.rawValue) " + keys.sorted().map(\.description).joined(separator: "+")
        case .asked(let keys): "asked " + keys.sorted().map(\.description).joined(separator: "+")
        case .notFound(let query): "notFound \(query)"
        }
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "cannot find type 'SessionModel' in scope."

- [ ] **Step 3: Implement the session model, the demo script, and the hints**

**File: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
```swift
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
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/DemoScript.swift`**
```swift
/// Table talk for the demo engine (launch argument `-demo`). It exercises every highlight kind:
/// cards, chips, a fuzzy match ("Eldridge blast"), voice commands, a line with no matches, and a "Couldn't find."
public enum DemoScript {
    public static let lines = [
        "Okay, I'm gonna sprint toward that long sword.",
        "The goblin is grappled, so you have advantage on the attack.",
        "Rules lawyer, look up the stunned condition.",
        "Then I cast fireball, an Eldridge blast.",
        "Can I take the dodge action as a bonus action?",
        "I cast vein on the rug.",
        "Rules lawyer, what does dash do?",
        "She's still concentrating on hold person.",
        "Rules lawyer, look up the toll the dead spell.",
    ]
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/SpeechHints.swift`**
```swift
public enum SpeechHints {
    /// Vocabulary hints for Apple Dictation: the wake phrase plus every condition.
    public static let contextualStrings = [
        "Rules Lawyer", "Blinded", "Charmed", "Deafened", "Exhaustion", "Frightened", "Grappled", "Incapacitated",
        "Invisible", "Paralyzed", "Petrified", "Poisoned", "Prone", "Restrained", "Stunned", "Unconscious",
    ]
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: 20 tests pass. If `demoScriptThroughTheSRDPack` fails, stop and report the actual detections. Don't change the expectations, the pack, or the core matcher to make it pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add session model and demo script"
```

### Task 6: SwiftUI views

**Files:**
- Modify: `Packages/RulesLawyerApp/Package.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/Theme.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/BottomAnchoredFlow.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptStripView.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/ListeningIndicator.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/InterimFeedView.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/AppRootView.swift`
- Test: `Packages/RulesLawyerApp/Tests/AppUITests/BottomAnchoredFlowTests.swift`

**Interfaces:**
- Produces:
  - `public struct AppRootView: View`. It loads `srd-5.1.json` from the main bundle and picks the engine: `-demo` selects `ScriptedEngine(lines: DemoScript.lines)`, and `-demoFast` shortens its delays. Otherwise it uses `AppleSpeechEngine.preferred`.
  - Accessibility identifiers used by the UI tests: `listeningButton`, `listeningIndicator`, `settingsButton`, `transcriptStrip`, `transcriptStatus`, `engineLabel`, `showLiveTranscriptToggle`, `feedList`, `reader`.
  - `UserDefaults` keys: `showLiveTranscript` (default on) and `transcriptStripCollapsed` (default off).

`InterimFeedView` is a stand-in list and reader so the strip can be tried at the table before step 3. Step 3 deletes it. Snapshot tests are out of scope, per the spec; the UI tests and Task 8 cover the views.

- [ ] **Step 1: Add the AppUI target**

**File: `Packages/RulesLawyerApp/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerApp",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "LiveSession", targets: ["LiveSession"]),
        .library(name: "AppUI", targets: ["AppUI"]),
    ],
    dependencies: [
        .package(path: "../RulesLawyerCore"),
        .package(path: "../Listening"),
    ],
    targets: [
        .target(
            name: "LiveSession",
            dependencies: [
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
            ]
        ),
        .target(
            name: "AppUI",
            dependencies: [
                "LiveSession",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
            ]
        ),
        .testTarget(
            name: "LiveSessionTests",
            dependencies: [
                "LiveSession",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
            ]
        ),
        .testTarget(name: "AppUITests", dependencies: ["AppUI"]),
    ]
)
```

- [ ] **Step 2: Write the failing layout test**

**File: `Packages/RulesLawyerApp/Tests/AppUITests/BottomAnchoredFlowTests.swift`**
```swift
@testable import AppUI
import Testing

struct BottomAnchoredFlowTests {
    @Test func fillsEachRowBeforeWrapping() {
        let rows = BottomAnchoredFlow.rows(for: [40, 40, 40, 40], width: 100, spacing: 5)
        #expect(rows == [[0, 1], [2, 3]])
    }

    @Test func spacingCountsTowardTheRowWidth() {
        #expect(BottomAnchoredFlow.rows(for: [50, 50], width: 100, spacing: 5) == [[0], [1]])
        #expect(BottomAnchoredFlow.rows(for: [50, 50], width: 105, spacing: 5) == [[0, 1]])
    }

    @Test func anItemWiderThanTheRowGetsARowToItself() {
        let rows = BottomAnchoredFlow.rows(for: [30, 300, 30], width: 100, spacing: 5)
        #expect(rows == [[0], [1], [2]])
    }

    @Test func noItemsMeansNoRows() {
        #expect(BottomAnchoredFlow.rows(for: [], width: 100, spacing: 5).isEmpty)
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "Source files for target AppUI should be located under 'Sources/AppUI'," because there are no sources yet.

- [ ] **Step 4: Add the theme and the layout**

**File: `Packages/RulesLawyerApp/Sources/AppUI/Theme.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

enum Theme {
    static let gold = Color(red: 0.95, green: 0.75, blue: 0.25)

    static func color(for category: TermCategory) -> Color {
        switch category {
        case .condition: .orange
        case .spell: .purple
        case .action: .blue
        case .rule: .teal
        case .classFeature: .red
        case .speciesTrait: .green
        case .weapon: .cyan
        case .weaponProperty: .mint
        case .armor: .brown
        case .magicItem: .pink
        case .feat: .indigo
        case .other: .gray
        }
    }

    static func label(for category: TermCategory) -> String {
        switch category {
        case .condition: "Condition"
        case .spell: "Spell"
        case .action: "Action"
        case .rule: "Rule"
        case .classFeature: "Class feature"
        case .speciesTrait: "Species trait"
        case .weapon: "Weapon"
        case .weaponProperty: "Weapon property"
        case .armor: "Armor"
        case .magicItem: "Magic item"
        case .feat: "Feat"
        case .other: "Other"
        }
    }

    static func color(for indicator: IndicatorState) -> Color {
        switch indicator {
        case .off: .gray
        case .working: .green.opacity(0.45)
        case .listening: .green
        case .held: gold
        case .problem: .red
        }
    }
}

enum SettingsKey {
    static let showLiveTranscript = "showLiveTranscript"
    static let transcriptCollapsed = "transcriptStripCollapsed"
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/BottomAnchoredFlow.swift`**
```swift
import SwiftUI

/// Wraps its subviews into rows like text and pins the last row to the bottom.
/// It is always `maxLines` rows tall; earlier rows sit above the top edge, where the strip clips them.
struct BottomAnchoredFlow: Layout {
    var maxLines: Int
    var lineHeight: CGFloat
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 600, height: CGFloat(maxLines) * lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = Self.rows(for: subviews.map { $0.sizeThatFits(.unspecified).width }, width: bounds.width, spacing: spacing)
        for (rowFromBottom, row) in rows.reversed().enumerated() {
            let y = bounds.maxY - CGFloat(rowFromBottom + 1) * lineHeight
            var x = bounds.minX
            for index in row {
                let width = min(subviews[index].sizeThatFits(.unspecified).width, bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: lineHeight))
                x += width + spacing
            }
        }
    }

    /// Greedy line breaking: each row holds as many items as fit. An item wider than a row gets a row to itself.
    static func rows(for widths: [CGFloat], width: CGFloat, spacing: CGFloat) -> [[Int]] {
        var rows: [[Int]] = []
        var current: [Int] = []
        var used: CGFloat = 0
        for (index, itemWidth) in widths.enumerated() {
            let needed = current.isEmpty ? itemWidth : used + spacing + itemWidth
            if !current.isEmpty, needed > width {
                rows.append(current)
                current = [index]
                used = itemWidth
            } else {
                current.append(index)
                used = needed
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}
```

- [ ] **Step 5: Add the strip**

**File: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptStripView.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

/// The live transcript along the bottom of the main screen. It never freezes, even when the feed is held.
struct TranscriptStripView: View {
    let session: SessionModel
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 24

    var body: some View {
        VStack(spacing: 4) {
            handle
            HStack(alignment: .bottom, spacing: 12) {
                BottomAnchoredFlow(maxLines: collapsed ? 1 : 3, lineHeight: lineHeight) {
                    let words = session.stripWords
                    let caretID = words.last?.runs.first?.style == .volatile ? words.last?.id : nil
                    ForEach(words) { word in
                        StripWordView(word: word, showsCaret: word.id == caretID) { session.selectHighlight($0) }
                    }
                    if let message = session.statusMessage {
                        Text(message)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("transcriptStatus")
                    }
                }
                .clipped()
                .mask(fade)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("transcriptStrip")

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
```

- [ ] **Step 6: Add the indicator, Settings, and the interim list and reader**

**File: `Packages/RulesLawyerApp/Sources/AppUI/ListeningIndicator.swift`**
```swift
import Listening
import LiveSession
import SwiftUI

/// The dot in the top bar. Tapping it shows which engine, language, and microphone are in use.
struct ListeningIndicator: View {
    let session: SessionModel
    @State private var showingDetails = false

    var body: some View {
        Button { showingDetails = true } label: {
            Circle()
                .fill(Theme.color(for: session.indicator))
                .frame(width: 12, height: 12)
                .padding(10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Listening details")
        .accessibilityIdentifier("listeningIndicator")
        .popover(isPresented: $showingDetails) {
            EngineDetails(session: session)
                .padding()
                .frame(minWidth: 280)
        }
    }
}

struct EngineDetails: View {
    let session: SessionModel

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
            row("Transcription", session.engineKind.displayName)
            row("Language", session.listening.info?.localeName ?? "Shown once listening starts")
            row("Input", session.listening.info?.inputName ?? "Shown once listening starts")
            if let message = session.statusMessage {
                row("Status", message)
            }
        }
        .accessibilityIdentifier("engineDetails")
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value)
        }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`**
```swift
import LiveSession
import SwiftUI

/// The Listening section of Settings. The other sections arrive with the settings step.
struct SettingsView: View {
    let session: SessionModel
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Listening") {
                    Toggle("Show live transcript", isOn: $showLiveTranscript)
                        .accessibilityIdentifier("showLiveTranscriptToggle")
                    LabeledContent("Transcription engine", value: session.engineKind.displayName)
                    LabeledContent("Language", value: session.listening.info?.localeName ?? "Shown once listening starts")
                    LabeledContent("Input", value: session.listening.info?.inputName ?? "Shown once listening starts")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/InterimFeedView.swift`**
```swift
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
```

- [ ] **Step 7: Add the main screen and the root view**

**File: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
```swift
import Listening
import LiveSession
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainScreen: View {
    let session: SessionModel
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            InterimFeedView(session: session)
            if showLiveTranscript {
                TranscriptStripView(session: session)
            }
        }
        .sheet(isPresented: $showingSettings) { SettingsView(session: session) }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                session.tick()
            }
        }
        .task { await AudioSessionMonitor.run(for: session.listening) }
        .onChange(of: session.listening.isActive, initial: true) { _, active in
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = active
            #endif
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("Rules Lawyer").font(.title2.bold())
            ListeningIndicator(session: session)
            Spacer()
            if session.feed.newCount > 0 {
                Button("↑ \(session.feed.newCount) new") { session.showNew() }
                    .buttonStyle(.bordered)
                    .tint(Theme.gold)
            }
            Button(ListeningAction(status: session.listening.status).title) {
                Task { await session.performListeningAction() }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("listeningButton")
            Button { showingSettings = true } label: {
                Image(systemName: "gearshape").imageScale(.large)
            }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("settingsButton")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/AppRootView.swift`**
```swift
import Foundation
import Listening
import LiveSession
import SwiftUI

/// The app's whole window. Launch with `-demo` to replay `DemoScript` instead of using the microphone.
public struct AppRootView: View {
    @State private var launch = AppLaunch.make(arguments: ProcessInfo.processInfo.arguments, bundle: .main)

    public init() {}

    public var body: some View {
        Group {
            switch launch {
            case .success(let session):
                MainScreen(session: session)
            case .failure(let error):
                ContentUnavailableView("Rules couldn't be loaded", systemImage: "exclamationmark.triangle", description: Text(String(describing: error)))
            }
        }
        .preferredColorScheme(.dark)
    }
}

@MainActor
enum AppLaunch {
    static func make(arguments: [String], bundle: Bundle) -> Result<SessionModel, any Error> {
        Result {
            guard let url = bundle.url(forResource: "srd-5.1", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "srd-5.1.json"])
            }
            let library = try ContentLibrary.bundled(at: url)
            let engine: any TranscriptionEngine
            if arguments.contains("-demo") {
                let fast = arguments.contains("-demoFast")
                engine = ScriptedEngine(lines: DemoScript.lines, wordDelay: .milliseconds(fast ? 40 : 250), linePause: .seconds(fast ? 0.3 : 2))
            } else {
                engine = AppleSpeechEngine.preferred(contextualStrings: SpeechHints.contextualStrings)
            }
            return SessionModel(library: library, engine: engine)
        }
    }
}
```

- [ ] **Step 8: Run the tests and build for iOS**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: two test runs pass, with 20 tests (`LiveSession`) and 4 tests (`AppUI`).

Run: `(cd Packages/RulesLawyerApp && xcodebuild -scheme RulesLawyerApp-Package -destination 'generic/platform=iOS' build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)")`
Expected: only "** BUILD SUCCEEDED **".

- [ ] **Step 9: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add live strip and main screen views"
```

### Task 7: Xcode app and UI tests

**Files:**
- Create: `App/RulesLawyer.xcodeproj/project.pbxproj`
- Create: `App/RulesLawyer.xcodeproj/xcshareddata/xcschemes/RulesLawyer.xcscheme`
- Create: `App/Config/Info.plist`
- Create: `App/Config/Base.xcconfig`
- Create: `App/Config/Local.xcconfig.example`
- Create: `App/RulesLawyer/RulesLawyerApp.swift`
- Create: `App/RulesLawyerUITests/LiveStripUITests.swift`
- Modify: `.gitignore`

The project uses synchronized folders (`objectVersion = 77`): any file added to `App/RulesLawyer/` or `App/RulesLawyerUITests/` joins its target with no project edit. The project references the pack at `../content/srd-5.1.json` and copies it into the app bundle. The local package is `../Packages/RulesLawyerApp`, linked through its `AppUI` product.

- [ ] **Step 1: Ignore local signing and Xcode user data**

Run: `printf 'App/Config/Local.xcconfig\nxcuserdata/\n' >> .gitignore`

- [ ] **Step 2: Add the configuration files**

**File: `App/Config/Info.plist`**
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>UIBackgroundModes</key>
	<array>
		<string>audio</string>
	</array>
</dict>
</plist>
```

**File: `App/Config/Base.xcconfig`**
```text
// Shared settings for every target. Signing lives in Local.xcconfig, which git ignores.
// To run on an iPad, copy Local.xcconfig.example to Local.xcconfig and fill in your Team ID.
#include? "Local.xcconfig"
```

**File: `App/Config/Local.xcconfig.example`**
```text
// Copy to Local.xcconfig. Your Team ID is under Membership details at developer.apple.com/account.
DEVELOPMENT_TEAM = ABCDE12345
```

- [ ] **Step 3: Add the project and the shared scheme**

Write these with the file tool exactly as shown, tabs included. Don't generate them with Xcode.

**File: `App/RulesLawyer.xcodeproj/project.pbxproj`**
```text
// !$*UTF8*$!
{
	archiveVersion = 1;
	classes = {
	};
	objectVersion = 77;
	objects = {

/* Begin PBXBuildFile section */
		AA0000000000000000000101 /* AppUI in Frameworks */ = {isa = PBXBuildFile; productRef = AA0000000000000000000601 /* AppUI */; };
		AA0000000000000000000102 /* srd-5.1.json in Resources */ = {isa = PBXBuildFile; fileRef = AA0000000000000000000203 /* srd-5.1.json */; };
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
		AA0000000000000000000701 /* PBXContainerItemProxy */ = {
			isa = PBXContainerItemProxy;
			containerPortal = AA0000000000000000000001 /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = AA0000000000000000000401;
			remoteInfo = RulesLawyer;
		};
/* End PBXContainerItemProxy section */

/* Begin PBXFileReference section */
		AA0000000000000000000201 /* RulesLawyer.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = RulesLawyer.app; sourceTree = BUILT_PRODUCTS_DIR; };
		AA0000000000000000000202 /* RulesLawyerUITests.xctest */ = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = RulesLawyerUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };
		AA0000000000000000000203 /* srd-5.1.json */ = {isa = PBXFileReference; lastKnownFileType = text.json; name = "srd-5.1.json"; path = "../content/srd-5.1.json"; sourceTree = SOURCE_ROOT; };
		AA0000000000000000000204 /* Base.xcconfig */ = {isa = PBXFileReference; lastKnownFileType = text.xcconfig; path = Base.xcconfig; sourceTree = "<group>"; };
		AA0000000000000000000205 /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };
/* End PBXFileReference section */

/* Begin PBXFileSystemSynchronizedRootGroup section */
		AA0000000000000000000301 /* RulesLawyer */ = {
			isa = PBXFileSystemSynchronizedRootGroup;
			path = RulesLawyer;
			sourceTree = "<group>";
		};
		AA0000000000000000000302 /* RulesLawyerUITests */ = {
			isa = PBXFileSystemSynchronizedRootGroup;
			path = RulesLawyerUITests;
			sourceTree = "<group>";
		};
/* End PBXFileSystemSynchronizedRootGroup section */

/* Begin PBXFrameworksBuildPhase section */
		AA0000000000000000000811 /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA0000000000000000000101 /* AppUI in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		AA0000000000000000000821 /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		AA0000000000000000000901 = {
			isa = PBXGroup;
			children = (
				AA0000000000000000000301 /* RulesLawyer */,
				AA0000000000000000000302 /* RulesLawyerUITests */,
				AA0000000000000000000903 /* Config */,
				AA0000000000000000000904 /* Content */,
				AA0000000000000000000902 /* Products */,
			);
			sourceTree = "<group>";
		};
		AA0000000000000000000902 /* Products */ = {
			isa = PBXGroup;
			children = (
				AA0000000000000000000201 /* RulesLawyer.app */,
				AA0000000000000000000202 /* RulesLawyerUITests.xctest */,
			);
			name = Products;
			sourceTree = "<group>";
		};
		AA0000000000000000000903 /* Config */ = {
			isa = PBXGroup;
			children = (
				AA0000000000000000000204 /* Base.xcconfig */,
				AA0000000000000000000205 /* Info.plist */,
			);
			path = Config;
			sourceTree = "<group>";
		};
		AA0000000000000000000904 /* Content */ = {
			isa = PBXGroup;
			children = (
				AA0000000000000000000203 /* srd-5.1.json */,
			);
			name = Content;
			sourceTree = "<group>";
		};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		AA0000000000000000000401 /* RulesLawyer */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = AA0000000000000000000A02 /* Build configuration list for PBXNativeTarget "RulesLawyer" */;
			buildPhases = (
				AA0000000000000000000810 /* Sources */,
				AA0000000000000000000811 /* Frameworks */,
				AA0000000000000000000812 /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				AA0000000000000000000301 /* RulesLawyer */,
			);
			name = RulesLawyer;
			packageProductDependencies = (
				AA0000000000000000000601 /* AppUI */,
			);
			productName = RulesLawyer;
			productReference = AA0000000000000000000201 /* RulesLawyer.app */;
			productType = "com.apple.product-type.application";
		};
		AA0000000000000000000402 /* RulesLawyerUITests */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = AA0000000000000000000A03 /* Build configuration list for PBXNativeTarget "RulesLawyerUITests" */;
			buildPhases = (
				AA0000000000000000000820 /* Sources */,
				AA0000000000000000000821 /* Frameworks */,
				AA0000000000000000000822 /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
				AA0000000000000000000B01 /* PBXTargetDependency */,
			);
			fileSystemSynchronizedGroups = (
				AA0000000000000000000302 /* RulesLawyerUITests */,
			);
			name = RulesLawyerUITests;
			productName = RulesLawyerUITests;
			productReference = AA0000000000000000000202 /* RulesLawyerUITests.xctest */;
			productType = "com.apple.product-type.bundle.ui-testing";
		};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		AA0000000000000000000001 /* Project object */ = {
			isa = PBXProject;
			attributes = {
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 2720;
				LastUpgradeCheck = 2720;
				TargetAttributes = {
					AA0000000000000000000401 = {
						CreatedOnToolsVersion = 27.2;
					};
					AA0000000000000000000402 = {
						CreatedOnToolsVersion = 27.2;
						TestTargetID = AA0000000000000000000401;
					};
				};
			};
			buildConfigurationList = AA0000000000000000000A01 /* Build configuration list for PBXProject "RulesLawyer" */;
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = AA0000000000000000000901;
			minimizedProjectReferenceProxies = 1;
			packageReferences = (
				AA0000000000000000000501 /* XCLocalSwiftPackageReference "../Packages/RulesLawyerApp" */,
			);
			preferredProjectObjectVersion = 77;
			productRefGroup = AA0000000000000000000902 /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				AA0000000000000000000401 /* RulesLawyer */,
				AA0000000000000000000402 /* RulesLawyerUITests */,
			);
		};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		AA0000000000000000000812 /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA0000000000000000000102 /* srd-5.1.json in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		AA0000000000000000000822 /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		AA0000000000000000000810 /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		AA0000000000000000000820 /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		AA0000000000000000000B01 /* PBXTargetDependency */ = {
			isa = PBXTargetDependency;
			target = AA0000000000000000000401 /* RulesLawyer */;
			targetProxy = AA0000000000000000000701 /* PBXContainerItemProxy */;
		};
/* End PBXTargetDependency section */

/* Begin XCBuildConfiguration section */
		AA0000000000000000000C01 /* Debug */ = {
			isa = XCBuildConfiguration;
			baseConfigurationReference = AA0000000000000000000204 /* Base.xcconfig */;
			buildSettings = {
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_TESTABILITY = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				GCC_DYNAMIC_NO_PIC = NO;
				GCC_OPTIMIZATION_LEVEL = 0;
				GCC_PREPROCESSOR_DEFINITIONS = (
					"DEBUG=1",
					"$(inherited)",
				);
				IPHONEOS_DEPLOYMENT_TARGET = 26.0;
				LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_VERSION = 6.0;
			};
			name = Debug;
		};
		AA0000000000000000000C02 /* Release */ = {
			isa = XCBuildConfiguration;
			baseConfigurationReference = AA0000000000000000000204 /* Base.xcconfig */;
			buildSettings = {
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				IPHONEOS_DEPLOYMENT_TARGET = 26.0;
				LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
				MTL_ENABLE_DEBUG_INFO = NO;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_VERSION = 6.0;
				VALIDATE_PRODUCT = YES;
			};
			name = Release;
		};
		AA0000000000000000000C11 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = Config/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = "Rules Lawyer";
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.entertainment";
				INFOPLIST_KEY_NSMicrophoneUsageDescription = "Rules Lawyer listens to your table so it can show the rules you mention. Audio stays on this iPad and is never saved.";
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 0.1;
				PRODUCT_BUNDLE_IDENTIFIER = com.matthewdick.ruleslawyer;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = 2;
			};
			name = Debug;
		};
		AA0000000000000000000C12 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = Config/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = "Rules Lawyer";
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.entertainment";
				INFOPLIST_KEY_NSMicrophoneUsageDescription = "Rules Lawyer listens to your table so it can show the rules you mention. Audio stays on this iPad and is never saved.";
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 0.1;
				PRODUCT_BUNDLE_IDENTIFIER = com.matthewdick.ruleslawyer;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = 2;
			};
			name = Release;
		};
		AA0000000000000000000C21 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				MARKETING_VERSION = 0.1;
				PRODUCT_BUNDLE_IDENTIFIER = com.matthewdick.ruleslawyer.uitests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SWIFT_EMIT_LOC_STRINGS = NO;
				TARGETED_DEVICE_FAMILY = 2;
				TEST_TARGET_NAME = RulesLawyer;
			};
			name = Debug;
		};
		AA0000000000000000000C22 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				MARKETING_VERSION = 0.1;
				PRODUCT_BUNDLE_IDENTIFIER = com.matthewdick.ruleslawyer.uitests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SWIFT_EMIT_LOC_STRINGS = NO;
				TARGETED_DEVICE_FAMILY = 2;
				TEST_TARGET_NAME = RulesLawyer;
			};
			name = Release;
		};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		AA0000000000000000000A01 /* Build configuration list for PBXProject "RulesLawyer" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				AA0000000000000000000C01 /* Debug */,
				AA0000000000000000000C02 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		AA0000000000000000000A02 /* Build configuration list for PBXNativeTarget "RulesLawyer" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				AA0000000000000000000C11 /* Debug */,
				AA0000000000000000000C12 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		AA0000000000000000000A03 /* Build configuration list for PBXNativeTarget "RulesLawyerUITests" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				AA0000000000000000000C21 /* Debug */,
				AA0000000000000000000C22 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
/* End XCConfigurationList section */

/* Begin XCLocalSwiftPackageReference section */
		AA0000000000000000000501 /* XCLocalSwiftPackageReference "../Packages/RulesLawyerApp" */ = {
			isa = XCLocalSwiftPackageReference;
			relativePath = ../Packages/RulesLawyerApp;
		};
/* End XCLocalSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
		AA0000000000000000000601 /* AppUI */ = {
			isa = XCSwiftPackageProductDependency;
			package = AA0000000000000000000501 /* XCLocalSwiftPackageReference "../Packages/RulesLawyerApp" */;
			productName = AppUI;
		};
/* End XCSwiftPackageProductDependency section */
	};
	rootObject = AA0000000000000000000001 /* Project object */;
}
```

**File: `App/RulesLawyer.xcodeproj/xcshareddata/xcschemes/RulesLawyer.xcscheme`**
```xml
<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2720"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "AA0000000000000000000401"
               BuildableName = "RulesLawyer.app"
               BlueprintName = "RulesLawyer"
               ReferencedContainer = "container:RulesLawyer.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference
            skipped = "NO"
            parallelizable = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "AA0000000000000000000402"
               BuildableName = "RulesLawyerUITests.xctest"
               BlueprintName = "RulesLawyerUITests"
               ReferencedContainer = "container:RulesLawyer.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "AA0000000000000000000401"
            BuildableName = "RulesLawyer.app"
            BlueprintName = "RulesLawyer"
            ReferencedContainer = "container:RulesLawyer.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
      <CommandLineArguments>
         <CommandLineArgument
            argument = "-demo"
            isEnabled = "NO">
         </CommandLineArgument>
      </CommandLineArguments>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "AA0000000000000000000401"
            BuildableName = "RulesLawyer.app"
            BlueprintName = "RulesLawyer"
            ReferencedContainer = "container:RulesLawyer.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
```

Run: `plutil -lint App/RulesLawyer.xcodeproj/project.pbxproj && xcodebuild -project App/RulesLawyer.xcodeproj -list`
Expected: "OK", and the scheme list includes `RulesLawyer`.

- [ ] **Step 4: Add the app entry point and the UI tests**

**File: `App/RulesLawyer/RulesLawyerApp.swift`**
```swift
import AppUI
import SwiftUI

@main
struct RulesLawyerApp: App {
    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
    }
}
```

**File: `App/RulesLawyerUITests/LiveStripUITests.swift`**
```swift
import XCTest

final class LiveStripUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDemoTranscriptHighlightsOpenTheReader() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-showLiveTranscript", "YES"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Not listening. Tap Start listening."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["engineLabel"].label, "Demo transcript")

        app.buttons["listeningButton"].tap()
        XCTAssertEqual(app.buttons["listeningButton"].label, "Pause")

        let fireball = app.buttons["fireball,"]
        XCTAssertTrue(fireball.waitForExistence(timeout: 20))
        app.buttons["listeningButton"].tap()
        fireball.tap()

        XCTAssertTrue(app.staticTexts["Fireball"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Paused"].exists)
    }

    @MainActor
    func testSettingsToggleHidesAndShowsTheLiveTranscript() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()

        let strip = app.otherElements["transcriptStrip"]
        let shownAtLaunch = strip.waitForExistence(timeout: 5)

        toggleLiveTranscript(in: app)
        XCTAssertEqual(strip.waitForExistence(timeout: 2), !shownAtLaunch)

        toggleLiveTranscript(in: app)
        XCTAssertEqual(strip.waitForExistence(timeout: 2), shownAtLaunch)
    }

    @MainActor
    private func toggleLiveTranscript(in app: XCUIApplication) {
        app.buttons["settingsButton"].tap()
        let toggle = app.switches["showLiveTranscriptToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.tap()
        app.buttons["Done"].tap()
    }
}
```

- [ ] **Step 5: Run the UI tests in the iPad simulator**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test 2>&1 | grep -E "error:|warning:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: both test cases pass, then "TEST SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found." If that simulator isn't installed, run `xcrun simctl list devices available | grep iPad` and use any iPad.

- [ ] **Step 6: Look at the demo**

```bash
xcrun simctl boot "iPad Pro 13-inch (M5)" 2>/dev/null; xcrun simctl bootstatus "iPad Pro 13-inch (M5)" -b
xcrun simctl install booted /tmp/rules-lawyer-dd/Build/Products/Debug-iphonesimulator/RulesLawyer.app
xcrun simctl launch booted com.matthewdick.ruleslawyer -demo
sleep 3 && xcrun simctl io booted screenshot /tmp/rules-lawyer-idle.png
```

Expected: a dark screen. The top bar has "Rules Lawyer", a grey dot, and "Start listening". At the bottom, the strip says "Not listening. Tap Start listening.", with a faint "Demo transcript" label at the trailing edge. Include the screenshot path in your report.

- [ ] **Step 7: Commit**

```bash
git add .gitignore App
git status --short App
git commit -m "Add iPad app project and UI tests"
```

Before committing, check that `git status` lists no `xcuserdata` or `Local.xcconfig` files.

### Task 8: Run on the iPad (owner, by hand)

An agent can't do this task. It needs the owner's Apple account and the physical iPad. Agents executing this plan stop after Task 7 and report.

- [ ] **Step 1: Set up signing once**

```bash
cp App/Config/Local.xcconfig.example App/Config/Local.xcconfig
```

Replace `ABCDE12345` with the Team ID from [developer.apple.com/account](https://developer.apple.com/account) under Membership details. Don't set the team in Xcode's Signing tab: that writes it into the project file.

- [ ] **Step 2: Run it**

1. Connect the iPad and open `App/RulesLawyer.xcodeproj`.
2. Choose the iPad as the run destination and press Run.
3. The first time, iPadOS asks you to turn on Developer Mode (Settings → Privacy & Security) and to trust the developer profile (Settings → General → VPN & Device Management).

- [ ] **Step 3: Checklist at the table**

- [ ] Tap Start listening and allow the microphone. If "Downloading the speech model…" appears, it finishes and the status changes to listening (green dot).
- [ ] The strip's engine label says **Apple Speech**. If it says Apple Dictation, note it: that answers the spec's open question about this iPad. (Result on the owner's iPad 9th gen, iPadOS 26.7.3: Apple Dictation, because its 8-core Neural Engine doesn't support `SpeechTranscriber`.)
- [ ] The indicator popover shows the engine, "English (United States)", and "iPad microphone" (or your external mic).
- [ ] Words appear dimmed and italic as you speak, then settle into plain text.
- [ ] "I cast fireball" underlines fireball in purple. Tapping it opens Fireball in the reader.
- [ ] "Rules lawyer, what does dash do?" shows "Rules lawyer" in gold, "dash" with a gold underline, and Dash in the list marked Asked.
- [ ] Pause shows "Paused" and stops new words. Resume continues.
- [ ] Lock the iPad for 30 seconds while talking, then unlock. The strip shows what was said while it was locked.
- [ ] Start a Siri request or a FaceTime call. The strip shows "Paused while another app uses audio", then listening resumes on its own.
- [ ] Connect or disconnect a Bluetooth or USB mic. Listening restarts, and the popover shows the new input.
- [ ] Drag the strip's handle down to one line and back up to three. Settings → Show live transcript hides the strip.
- [ ] Note any term that's said often but never highlights. That's input for the corrections step.

## Deferred to later steps

| Item | Step |
|---|---|
| The real main screen: list rows, reader formatting, freeze on any touch, pin and mute, chip rows | 3 (replaces `InterimFeedView`) |
| Battery and thermal banners; the wake chime; the voice-command and chime toggles; resume-after-idle setting | 3 |
| Packs from `PackStore` instead of the bundled file | 4 |
| Long-press corrections in the strip | 5 |
| The rest of Settings | 6 |
| App icon, Whisper contingency engine, input device picker | 9 or as needed |
