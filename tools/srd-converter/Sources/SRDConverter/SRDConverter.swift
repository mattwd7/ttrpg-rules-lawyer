import ArgumentParser
import Foundation
import RulesContent
import SRDConverterCore

@main
struct SRDConverter: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "srd-converter",
        abstract: "Convert 5e-database SRD 5.1 data and the curated overlay into the bundled Rules Lawyer pack."
    )

    @Option(help: "Directory containing the downloaded 5e-SRD-*.json files.")
    var source: String = "tools/srd-converter/source"

    @Option(help: "Curated overlay file.")
    var overlay: String = "tools/srd-converter/overlay.json"

    @Option(help: "Where to write the pack.")
    var output: String = "content/srd-5.1.json"

    @Option(help: "Pack version. Increase it whenever the output changes.")
    var version: Int = 1

    func run() throws {
        let sourceData = try SRDSource.load(from: URL(fileURLWithPath: source))
        let overlayData = try JSONDecoder().decode(Overlay.self, from: Data(contentsOf: URL(fileURLWithPath: overlay)))
        let pack: Pack
        do {
            pack = try PackBuilder.build(source: sourceData, overlay: overlayData, version: version)
        } catch let error as ConversionError {
            throw ValidationError(error.description)
        }

        let outputURL = URL(fileURLWithPath: output)
        try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PackBuilder.encode(pack).write(to: outputURL)

        print("Wrote \(pack.entries.count) entries to \(output)")
        for category in TermCategory.allCases {
            let entries = pack.entries.filter { $0.category == category }
            guard !entries.isEmpty else { continue }
            let chips = entries.filter { $0.displaySize == .chip }.count
            print("  \(category.rawValue): \(entries.count) (\(chips) chips)")
        }
    }
}
