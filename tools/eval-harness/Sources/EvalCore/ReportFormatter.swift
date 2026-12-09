import Foundation

public enum ReportFormatter {
    public static func format(_ report: ScoreReport, labels: Labels) -> String {
        var lines = [
            "Phase 0 results (window \(clock(labels.windowStart))–\(clock(labels.windowEnd)))",
            "Card terms caught: \(ratio(report.cardHits, report.cardMentions, report.cardRecall))  [target ≥ \(percent(Scorer.cardRecallTarget))%]",
            "Card precision: \(ratio(report.cardTruePositives, report.cardDetections, report.cardPrecision))",
            "Chip detections: \(report.chipDetections)",
            "Wake phrase recognized: \(ratio(report.wakeHits, report.wakeMentions, report.wakeRecall))  [target ≥ \(percent(Scorer.wakeRecallTarget))%]",
            "Result: \(report.passes ? "PASS" : "FAIL")",
        ]
        if !report.misses.isEmpty {
            lines.append("Missed mentions:")
            lines += report.misses.map { "  [\(clock($0.mention.time))] \($0.mention.term) (\($0.kind.rawValue)): \"\($0.nearbyText)\"" }
        }
        if !report.falseAlarms.isEmpty {
            lines.append("False alarms:")
            lines += report.falseAlarms.map { "  [\(clock($0.start))] \($0.term): \"\($0.segmentText)\"" }
        }
        return lines.joined(separator: "\n")
    }

    static func percent(_ value: Double) -> Int { Int((value * 100).rounded()) }

    static func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.down))
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }

    static func ratio(_ numerator: Int, _ denominator: Int, _ value: Double?) -> String {
        guard let value else { return "\(numerator)/\(denominator) (n/a)" }
        return "\(numerator)/\(denominator) (\(Int((value * 100).rounded()))%)"
    }
}
