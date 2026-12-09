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

    public private(set) var status: ListeningStatus = .notStarted {
        didSet {
            if status != oldValue { onStatusChange(status) }
        }
    }
    public private(set) var info: EngineInfo?
    public var onEvent: (TranscriptEvent) -> Void = { _ in }
    /// Called after every status change, including interruptions and restarts that don't come from a button.
    public var onStatusChange: (ListeningStatus) -> Void = { _ in }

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
