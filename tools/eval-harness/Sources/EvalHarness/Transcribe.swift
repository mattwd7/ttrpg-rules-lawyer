import ArgumentParser
import AVFoundation
import CoreMedia
import EvalCore
import Foundation
import Speech

struct Transcribe: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Transcribe an audio file with SpeechTranscriber and write finalized segments as JSON Lines."
    )

    @Argument(help: "Audio file to transcribe (m4a, wav, aiff).")
    var audio: String

    @Option(name: .shortAndLong, help: "Where to write the transcript (.jsonl).")
    var output: String

    @Option(help: "BCP 47 locale identifier.")
    var locale: String = "en-US"

    func run() async throws {
        let locale = Locale(identifier: locale)
        guard SpeechTranscriber.isAvailable else {
            throw ValidationError("SpeechTranscriber isn't available on this Mac.")
        }
        let supported = await SpeechTranscriber.supportedLocales
        guard supported.contains(where: { $0.identifier(.bcp47) == locale.identifier(.bcp47) }) else {
            throw ValidationError("SpeechTranscriber doesn't support \(locale.identifier(.bcp47)).")
        }

        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            print("Preparing speech model…")
            try await request.downloadAndInstall()
        }

        let file = try AVAudioFile(forReading: URL(fileURLWithPath: audio))
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let started = Date()

        async let collected: [TranscriptSegment] = transcriber.results.reduce(into: []) { segments, result in
            let text = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                segments.append(TranscriptSegment(start: result.range.start.seconds, end: CMTimeRangeGetEnd(result.range).seconds, text: text))
            }
        }
        if let lastSample = try await analyzer.analyzeSequence(from: file) {
            try await analyzer.finalizeAndFinish(through: lastSample)
        } else {
            await analyzer.cancelAndFinishNow()
        }

        let segments = try await collected
        try TranscriptIO.write(segments, to: URL(fileURLWithPath: output))
        print("Wrote \(segments.count) segments to \(output) in \(Int(Date().timeIntervalSince(started))) s.")
    }
}
