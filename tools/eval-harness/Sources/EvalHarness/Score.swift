import ArgumentParser
import EvalCore
import Foundation

struct Score: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Score a transcript against hand-labeled mentions and print the phase 0 report."
    )

    @Option(help: "Transcript produced by `transcribe` (.jsonl).")
    var transcript: String

    @Option(help: "Hand labels for the evaluation window (.json).")
    var labels: String

    @Option(help: "Terms to evaluate (.json).")
    var terms: String = "terms.json"

    func run() throws {
        let segments = try TranscriptIO.read(from: URL(fileURLWithPath: transcript))
        let termList = try JSONDecoder().decode([TermSpec].self, from: Data(contentsOf: URL(fileURLWithPath: terms)))
        let labelSet = try JSONDecoder().decode(Labels.self, from: Data(contentsOf: URL(fileURLWithPath: labels)))

        let duplicates = Scorer.duplicateTerms(in: termList)
        guard duplicates.isEmpty else {
            throw ValidationError("Duplicate term names in \(terms): \(duplicates.joined(separator: ", "))")
        }

        let outside = Scorer.mentionsOutsideWindow(labels: labelSet)
        guard outside.isEmpty else {
            let list = outside.map { "\($0.term) at \($0.time) s" }.joined(separator: ", ")
            throw ValidationError("Labels fall outside the window \(labelSet.windowStart)–\(labelSet.windowEnd) s: \(list)")
        }

        let unknown = Scorer.unknownTerms(labels: labelSet, terms: termList)
        guard unknown.isEmpty else {
            throw ValidationError("Labels mention terms missing from \(terms): \(unknown.joined(separator: ", "))")
        }

        let detections = NaiveMatcher(terms: termList).detections(in: segments)
        let report = Scorer.score(segments: segments, detections: detections, labels: labelSet, terms: termList)
        print(ReportFormatter.format(report, labels: labelSet))
    }
}
