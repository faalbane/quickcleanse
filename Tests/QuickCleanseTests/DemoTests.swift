import Foundation
import Testing
@testable import QuickCleanse

/// The demo runs on the Macs of other people, so nothing in it may be real.
@Suite struct DemoTests {
    private let engine = DemoEngine(pause: .zero)

    private func findings(_ scan: Scan, _ choices: Choices = DemoData.choices) async -> [Finding] {
        var found: [Finding] = []
        for await event in engine.findings(scan, choices) { if case .found(let finding) = event { found.append(finding) } }
        return found
    }

    @Test func thereAreAbout38GigabytesToFind() {
        let bytes = Scan.allCases.flatMap(DemoData.findings).reduce(0) { $0 + $1.bytes }
        #expect((37_500_000_000...38_500_000_000).contains(bytes))
    }

    @Test func everythingIsInAFolderThatNoMacHas() {
        let leftovers = DemoData.apps.flatMap { DemoData.leftovers(of: $0.ref) }
        let paths = Scan.allCases.flatMap(DemoData.findings).map(\.url.path) + leftovers.map(\.url.path) + DemoData.entries().map(\.app.url.path)
            + DemoData.startupItems().flatMap { [$0.url.path, $0.program ?? ""] }
        #expect(paths.count > 60)
        #expect(paths.filter { !$0.hasPrefix("/Demo/") } == [])
    }

    @Test func whatWasMovedIsGoneUntilItIsPutBack() async throws {
        let junk = await findings(.junk)
        let outcome = try await engine.moveToTrash([junk[0]], DemoData.choices, pro: false) { _ in }
        #expect(outcome.done.map(\.original) == [junk[0].url])
        #expect(await findings(.junk).map(\.id) == junk.dropFirst().map(\.id))
        _ = await engine.putBack(outcome.done) { _ in }
        #expect(await findings(.junk).map(\.id) == junk.map(\.id))
    }

    @Test func takesProForTheSameThings() async {
        await #expect(throws: ProRequired.self) { try await engine.moveToTrash(DemoData.findings(.largeFiles), DemoData.choices, pro: false) { _ in } }
        await #expect(throws: ProRequired.self) { try await engine.switchStartup(DemoData.startupItems()[0], on: true, DemoData.choices, pro: false) }
    }

    @Test func looksOnlyInTheChosenFolders() async {
        var choices = DemoData.choices
        choices.largeFileFolders = [DemoData.places.home.appendingPathComponent("Movies")]
        let files = await findings(.largeFiles, choices)
        #expect(!files.isEmpty && files.allSatisfy { $0.url.path.hasPrefix("/Demo/Home/Movies/") })
        choices.keep.folders = [files[0].url]
        #expect(await findings(.largeFiles, choices).map(\.id) == files.dropFirst().map(\.id))
    }
}
