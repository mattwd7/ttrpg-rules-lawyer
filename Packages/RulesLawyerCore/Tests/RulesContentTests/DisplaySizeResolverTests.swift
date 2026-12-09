import Testing
@testable import RulesContent

@Suite struct DisplaySizeResolverTests {
    let resolver = DisplaySizeResolver(everydayWords: ["help", "Lucky", "stunned"])

    func entry(_ name: String, size: DisplaySize? = nil) -> Entry {
        Entry(id: name, name: name, category: .feat, body: "Text.", displaySize: size)
    }

    @Test func explicitSizeWins() {
        #expect(resolver.resolve(entry("Stunned", size: .card)) == .card)
    }

    @Test func singleEverydayWordIsChip() {
        #expect(resolver.resolve(entry("Lucky")) == .chip)
        #expect(resolver.resolve(entry("stunned")) == .chip)
    }

    @Test func uncommonSingleWordIsCard() {
        #expect(resolver.resolve(entry("Sharpshooter")) == .card)
    }

    @Test func multiWordNameIsCardEvenWhenWordsAreEveryday() {
        #expect(resolver.resolve(entry("Help Out")) == .card)
    }
}
