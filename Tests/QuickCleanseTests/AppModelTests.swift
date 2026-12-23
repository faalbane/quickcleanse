import Foundation
import Testing
@testable import QuickCleanse

@MainActor
@Suite struct AppModelTests {
    let engine = ScriptedEngine()
    let defaults = MemoryDefaults()
    let desktop = SilentDesktop()

    private func model(pro: Bool = false) -> AppModel {
        AppModel(engine: engine, places: Places(home: URL(fileURLWithPath: "/x"), applications: [], sharedLibrary: URL(fileURLWithPath: "/x/Shared"), volumes: URL(fileURLWithPath: "/x/Volumes")),
                 desktop: desktop, preferences: Preferences(defaults: defaults), pro: ProAccess(license: LicenseStore(product: .quickCleanse, defaults: defaults), isIncluded: pro), defaults: defaults)
    }

    private func scanned(_ findings: [Finding], as scan: Scan = .junk, pro: Bool = false) async -> AppModel {
        engine.events[scan] = findings.map { .found($0) }
        let model = model(pro: pro)
        await model.list(of: scan.pane)!.run(on: engine, with: model.preferences.choices)
        return model
    }

    /// Waits for work that a button started.
    private func until(_ isDone: () -> Bool) async {
        for _ in 0..<500 where !isDone() { try? await Task.sleep(nanoseconds: 2_000_000) }
        #expect(isDone())
    }

    // MARK: Scanning

    @Test func groupsFindingsByKindWithTheLargestFirst() async {
        let list = await scanned([.made("log", .log), .made("small", bytes: 5), .made("large", bytes: 50, isTicked: false)]).junk
        #expect(list.phase == .done)
        #expect(list.groups.map(\.category) == [.cache, .log])
        #expect(list.groups[0].findings.map(\.name) == ["large", "small"])
        #expect(list.bytes == 155 && list.tickedFindings.map(\.name) == ["small", "log"])
    }

    @Test func scansOneThingAfterTheOther() async {
        let model = model()
        model.scanEverything()
        await until { model.lists.allSatisfy { $0.phase == .done } }
        #expect(engine.calls == ["scan junk", "scan developer", "scan largeFiles"])
    }

    @Test func aStoppedScanKeepsWhatItFoundAndSaysSo() async {
        engine.isEndless = true
        engine.events[.junk] = [.found(.made("one"))]
        let model = model()
        model.scanEverything()
        await until { model.junk.findings.count == 1 }
        model.stopScanning()
        #expect(model.junk.phase == .stopped && model.junk.findings.count == 1)
        #expect(model.developer.phase == .new && model.largeFiles.phase == .new)
    }

    @Test func aNewScanTakesOverFromTheOneThatIsRunning() async {
        engine.isEndless = true
        let model = model()
        model.scanEverything()
        await until { model.junk.phase == .scanning }
        engine.isEndless = false
        model.scanEverything()
        await until { model.lists.allSatisfy { $0.phase == .done } }
        #expect(engine.calls == ["scan junk", "scan junk", "scan developer", "scan largeFiles"])
    }

    @Test func scansAgainWhenMacOSOpensAFolderThatWasClosed() async {
        let folder = URL(fileURLWithPath: "/x/Downloads")
        engine.events[.junk] = [.closed(ClosedFolder(url: folder, page: .filesAndFolders))]
        let model = model()
        await model.junk.run(on: engine, with: Choices())
        await model.becameActive()
        #expect(engine.calls.count == 1)
        engine.opened = [folder]
        await model.becameActive()
        await until { engine.calls.count == 2 }
    }

    @Test func aNewScanDoesNotTickWhatThePersonUnticked() async {
        let model = await scanned([.made("one"), .made("two"), .made("three")])
        model.junk.setTicked(false, model.junk.findings.filter { $0.name != "two" })
        await model.junk.run(on: engine, with: Choices())
        #expect(model.junk.tickedFindings.map(\.name) == ["two"])
        model.junk.setTicked(true, model.junk.findings.filter { $0.name == "one" })
        await model.move(model.junk.tickedFindings.filter { $0.name == "two" })
        await model.putBack()
        await model.junk.run(on: engine, with: Choices())
        #expect(model.junk.tickedFindings.map(\.name) == ["one"])
    }

    // MARK: Cleaning

    @Test func movesExactlyWhatTheButtonSaid() async {
        let model = await scanned([.made("one"), .made("two", isTicked: false)])
        model.moveTicked(in: model.junk)
        model.junk.setTicked(true, model.junk.findings)
        await until { !model.trash.items.isEmpty }
        #expect(model.trash.items.map(\.name) == ["one"])
    }

    @Test func movesNothingWhileTheListStillGrows() async {
        engine.isEndless = true
        engine.events[.junk] = [.found(.made("one"))]
        let model = model()
        model.scan(model.junk)
        await until { model.junk.findings.count == 1 }
        model.moveTicked(in: model.junk)
        try? await Task.sleep(nanoseconds: 50_000_000)
        #expect(engine.calls == ["scan junk"] && model.trash.items.isEmpty)
        model.stopScanning()
    }

    /// Quitting, or a crash, in the middle of a move must not lose the way back.
    @Test func everyItemIsSavedBeforeTheNextOneMovesAndQuittingWaitsForTheOneOnItsWay() async {
        let model = await scanned([.made("one", bytes: 3), .made("two", bytes: 2), .made("three", bytes: 1)])
        let gate = Gate()
        engine.beforeEach = { if $0.name == "two" { await gate.wait() } }
        let moving = Task { await model.move(model.junk.tickedFindings) }
        await until { TrashRecord(defaults: defaults).items.map(\.name) == ["one"] }
        #expect(model.trash.work != nil)

        var hasFinished = false
        let quitting = Task {
            await model.trash.finish()
            hasFinished = true
        }
        try? await Task.sleep(nanoseconds: 50_000_000)
        #expect(!hasFinished)
        await gate.open()
        await quitting.value
        #expect(TrashRecord(defaults: defaults).items.map(\.name) == ["one", "two"])
        await moving.value
        #expect(model.trash.items.map(\.name) == ["one", "two"] && model.trash.work == nil)
    }

    @Test func movesOnlyWhatIsTicked() async {
        let model = await scanned([.made("yes"), .made("no", isTicked: false)])
        await model.move(model.junk.tickedFindings)
        #expect(engine.calls.last == "move 1")
        #expect(model.junk.findings.map(\.name) == ["no"])
        #expect(model.trash.items.map(\.name) == ["yes"])
    }

    @Test func whatWasRefusedStaysOnTheListWithTheReason() async {
        let model = await scanned([.made("yes"), .made("locked")])
        engine.refusals[URL(fileURLWithPath: "/x/locked")] = .locked
        await model.move(model.junk.tickedFindings)
        #expect(model.junk.findings.map(\.name) == ["locked"])
        #expect(model.trash.skipped.map(\.reason) == [.locked])
    }

    @Test func cleaningAProSectionAsksForProAndMovesNothing() async {
        let model = await scanned([.made("build", .derivedData)], as: .developer)
        await model.move(model.developer.tickedFindings)
        #expect(model.isAskingForPro && model.trash.items.isEmpty && model.developer.findings.count == 1)
        #expect(engine.calls == ["scan developer"])

        let paid = await scanned([.made("build", .derivedData)], as: .developer, pro: true)
        await paid.move(paid.developer.tickedFindings)
        #expect(!paid.isAskingForPro && paid.trash.items.count == 1)
    }

    @Test func putBackReturnsItToTheListWithoutATick() async {
        let model = await scanned([.made("one")])
        await model.move(model.junk.tickedFindings)
        await model.putBack()
        #expect(model.junk.findings.map(\.name) == ["one"] && model.junk.ticked.isEmpty)
        #expect(model.trash.items.isEmpty && model.trash.news == "1 item put back where it was")
    }

    @Test func deletesExactlyWhatItMoved() async {
        let model = await scanned([.made("one", bytes: 2_000_000), .made("two", bytes: 1_000_000)])
        await model.move(model.junk.tickedFindings)
        #expect(model.trash.news == nil)
        await model.deleteForGood()
        #expect(engine.calls.last == "delete one, two")
        #expect(model.trash.items.isEmpty && model.trash.news == "\(Wording.size(3_000_000)) freed")
    }

    @Test func whatIsInTheTrashIsRememberedUntilItIsGone() async {
        let first = await scanned([.made("one"), .made("two")])
        await first.move(first.junk.tickedFindings)
        let later = model()
        #expect(later.trash.items == first.trash.items)
        engine.refusals[URL(fileURLWithPath: "/x/one")] = .gone
        await later.becameActive()
        #expect(later.trash.items.map(\.name) == ["two"])
        #expect(model().trash.items.map(\.name) == ["two"])
    }

    // MARK: Uninstalling

    private func choose(_ refusal: Refusal?) async -> AppModel {
        let model = model()
        engine.appFiles = [.made("settings", .leftover), .made("data", .leftover, isTicked: false)]
        let app = InstalledApp(url: URL(fileURLWithPath: "/x/Compass.app"), ref: .compass, version: nil)
        model.apps.choose(AppEntry(app: app, bytes: 5, lastOpened: nil, finding: .made("Compass.app", .app), refusal: refusal), Choices())
        await until { model.apps.leftovers?.count == 2 }
        return model
    }

    @Test func uninstallsTheAppWithWhatIsTicked() async {
        let model = await choose(nil)
        #expect(model.apps.canUninstall && !model.apps.hasOnlyLeftovers)
        await model.uninstallChosenApp()
        #expect(model.trash.items.map(\.name) == ["Compass.app", "settings"] && model.apps.chosen == nil)
    }

    @Test func leftoversThatWereRefusedStayOnThePageOfTheirApp() async {
        let model = await choose(nil)
        let settings = URL(fileURLWithPath: "/x/settings")
        engine.refusals[settings] = .notAllowed(.fullDiskAccess)
        engine.appState = .gone
        // It has documents now, and there is a new file.
        engine.appFiles = [.made("settings", .leftover), .made("data", .leftover, isTicked: false), .made("web", .leftover)]
        await model.uninstallChosenApp()
        await until { model.apps.leftovers?.count == 3 }
        #expect(model.apps.chosen?.app.ref == .compass && model.apps.state == .gone && model.apps.hasOnlyLeftovers)
        #expect(Set(model.apps.tickedLeftovers.map(\.name)) == ["settings", "web"] && model.apps.canUninstall)

        engine.refusals = [URL(fileURLWithPath: "/x/Compass.app"): .gone]
        await model.uninstallChosenApp()
        #expect(model.trash.items.map(\.name) == ["Compass.app", "settings", "web"] && model.apps.chosen == nil)
    }

    @Test func aSharedFolderThatWasRefusedStaysAlthoughItsAppCannotNameItAnyMore() async {
        let model = await choose(nil)
        engine.refusals[URL(fileURLWithPath: "/x/settings")] = .locked
        engine.appFiles = []
        await model.uninstallChosenApp()
        await until { model.apps.leftovers != nil }
        #expect(model.apps.tickedLeftovers.map(\.name) == ["settings"])
    }

    @Test func anAppThatWasPutBackCanBeUninstalledAgain() async {
        let model = await choose(nil)
        engine.refusals[URL(fileURLWithPath: "/x/settings")] = .locked
        engine.installed = [model.apps.chosen!]
        engine.appState = .gone
        await model.uninstallChosenApp()
        engine.refusals = [:]
        engine.appState = .closed
        await model.putBack()
        await until { model.apps.leftovers?.count == 2 && model.apps.state == .closed }
        #expect(model.apps.canUninstall && !model.apps.hasOnlyLeftovers)
    }

    @Test func leftoversWaitForAnAppThatOnlyFinderCanMove() async {
        let model = await choose(.needsPassword)
        #expect(model.apps.hasOnlyLeftovers && !model.apps.canUninstall)
        engine.appState = .gone
        await model.apps.watchChosen()
        #expect(model.apps.canUninstall)
        model.apps.setTicked(false, model.apps.leftovers!)
        #expect(!model.apps.canUninstall)
    }

    // MARK: What to leave alone

    @Test func theKeepListTakesEffectAtOnce() async {
        let model = await scanned([.made("compass", owners: [.compass]), .made("folder"), .made("other")])
        model.keep(.compass)
        model.keep(URL(fileURLWithPath: "/x/folder"))
        #expect(model.junk.findings.map(\.name) == ["other"] && model.junk.ticked.count == 1)
        model.keep(.compass)
        #expect(model.preferences.choices.keep.apps == [.compass])
    }
}

/// Holds work back until a test lets it go on.
private actor Gate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}
