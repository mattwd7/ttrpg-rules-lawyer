import Listening
import RulesContent
import Testing
@testable import LiveSession

struct ReaderPresentationTests {
    static let grapple = TermKey(category: .action, name: "Grapple")
    static let grappled = TermKey(category: .condition, name: "Grappled")

    static let library = ContentLibrary(packs: [Pack(id: "test", name: "Test", version: 1, ruleset: "5e-2014", entries: [
        Entry(id: "grapple", name: "Grapple", category: .action, body: "Grab.", displaySize: .chip),
        Entry(id: "grappled", name: "Grappled", category: .condition, body: "Held.", aliases: ["grapple"], displaySize: .card),
        Entry(id: "light", name: "Light", category: .spell, body: "Glow.", displaySize: .chip),
    ])], corrections: [])

    @Test func cardTermsComeFirstInTheReader() {
        let entries = Self.library.readerEntries(for: [Self.grapple, Self.grappled])
        #expect(entries.map(\.name) == ["Grappled", "Grapple"])
        #expect(Self.library.displaySize(for: [Self.grapple, Self.grappled]) == .card)
        #expect(Self.library.displaySize(for: [Self.grapple]) == .chip)
    }

    @Test func labelsNameTheCategory() {
        #expect(Self.library.entry(for: Self.grappled)?.labelWithCategory == "Grappled (condition)")
        #expect(TermCategory.weaponProperty.displayName == "Weapon property")
    }

    @Test func onlyMicrophoneAndModelFailuresGetAFullExplanation() {
        #expect(ListeningProblem(status: .failed(.microphoneDenied)) == .microphoneDenied)
        #expect(ListeningProblem(status: .failed(.modelUnavailable)) == .modelUnavailable)
        #expect(ListeningProblem(status: .failed(.engineFailed("x"))) == nil)
        #expect(ListeningProblem(status: .listening) == nil)
        #expect(ListeningProblem.microphoneDenied.actionTitle == "Open Settings")
        #expect(ListeningProblem.modelUnavailable.actionTitle == "Try again")
    }
}

struct DeviceConditionsTests {
    @Test func lowBatteryOnlyWhenNotCharging() {
        #expect(DeviceConditions(batteryLevel: 0.19, isCharging: false).banners == [.lowBattery])
        #expect(DeviceConditions(batteryLevel: 0.19, isCharging: true).banners.isEmpty)
        #expect(DeviceConditions(batteryLevel: 0.2, isCharging: false).banners.isEmpty)
        #expect(DeviceConditions(batteryLevel: nil).banners.isEmpty)
    }

    @Test func heatBannersAndPausing() {
        #expect(DeviceConditions(thermal: .fair).banners.isEmpty)
        #expect(DeviceConditions(thermal: .serious).banners == [.hot])
        #expect(DeviceConditions(thermal: .serious).requiresPause == false)
        #expect(DeviceConditions(batteryLevel: 0.1, thermal: .critical).banners == [.tooHot, .lowBattery])
        #expect(DeviceConditions(thermal: .critical).requiresPause)
    }
}
