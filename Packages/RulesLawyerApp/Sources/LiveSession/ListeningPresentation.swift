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
