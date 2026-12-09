import Foundation
import Testing
@testable import EvalCore

@Suite struct SeedTermsTests {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("terms.json")

    @Test func decodesWithUniqueNamesAndOneWakeTerm() throws {
        let terms = try JSONDecoder().decode([TermSpec].self, from: Data(contentsOf: url))

        #expect(terms.filter { $0.kind == .wake }.map(\.name) == ["Rules Lawyer"])
        let names = terms.map { Normalizer.normalize($0.name) }
        #expect(Set(names).count == names.count)
        #expect(terms.count >= 60)
    }
}
