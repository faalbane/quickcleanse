import Foundation
import Testing
@testable import QuickCleanse

@Suite struct AppScannerTests {
    let mac: MadeUpMac

    init() throws {
        mac = try MadeUpMac()
        try mac.app("Compass", id: "com.example.compass")
        try mac.app("Easel", id: "com.example.easel", in: mac.places.applications[1])
    }

    private func entries(_ choices: Choices = Choices(), open: [AppRef] = []) -> [String: AppEntry] {
        var entries: [String: AppEntry] = [:]
        AppScanner(places: mac.places, rules: mac.rules(choices, open: open), lastOpened: { _ in Date(timeIntervalSince1970: 1) }).scan { entries[$0.app.ref.name] = $0 }
        return entries
    }

    @Test func showsEveryAppWithItsSizeAndLastUse() throws {
        let entries = entries()
        #expect(entries.count == 2)
        #expect(entries.values.allSatisfy { $0.bytes >= 20_000 && $0.lastOpened == Date(timeIntervalSince1970: 1) && $0.finding != nil })
    }

    @Test func anOpenAppIsShownAndRefusedUntilItHasQuit() throws {
        let compass = try #require(entries(open: [.compass])["Compass"]?.finding)
        #expect(mac.remover(open: [.compass]).uninstall(compass, leftovers: []).skipped.map(\.reason) == [.open("Compass")])
        #expect(mac.remover().uninstall(compass, leftovers: []).done.count == 1)
    }

    @Test func aKeptAppSaysWhyItStays() {
        var choices = Choices()
        choices.keep.apps = [.compass]
        #expect(entries(choices)["Compass"]?.refusal == .kept("Compass"))
        #expect(entries(choices)["Compass"]?.finding == nil)
    }

    @Test func anAppThatBelongsToTheAdministratorSaysSoBeforeAnyoneTries() throws {
        let app = mac.places.applications[0].appendingPathComponent("Compass.app")
        #expect(chmod(app.path, 0o555) == 0)
        defer { chmod(app.path, 0o755) }
        #expect(entries()["Compass"]?.refusal == .needsPassword)
    }
}
