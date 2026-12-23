import Foundation
import Testing
@testable import QuickCleanse

@Suite struct RemoverTests {
    let mac: MadeUpMac
    let cache: URL

    init() throws {
        mac = try MadeUpMac()
        cache = try mac.file("Library/Caches/com.example.compass/maps/europe.map", bytes: 50_000)
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    // MARK: Moving to the Trash

    @Test func movesOnlyWhatItWasGivenAndSaysWhatItMoved() throws {
        let other = try mac.folder("Library/Caches/com.example.other")
        let finding = try mac.finding(cache, .cache)
        let outcome = try mac.remover().moveToTrash([finding], pro: false)

        #expect(outcome.skipped.isEmpty)
        #expect(outcome.done.map(\.original) == [cache])
        #expect(outcome.bytes == finding.bytes && finding.bytes >= 50_000)
        #expect(!mac.exists(cache) && mac.exists(other))
        #expect(mac.exists(mac.at(".Trash/com.example.compass/maps/europe.map")))
    }

    /// The list of what can go back is saved from these reports, so none may come late.
    @Test func reportsEveryItemBeforeTheNextOneMoves() throws {
        let reports = Reports()
        let meddling = MeddlingTrash(trash: mac.trash) { url in if url.lastPathComponent == "compass.log" { #expect(reports.names == ["com.example.compass"]) } }
        var remover = mac.remover(files: meddling)
        remover.itemDone = { reports.add($0.name) }
        let done = try remover.moveToTrash([mac.finding(cache, .cache), mac.finding(mac.file("Library/Logs/compass.log"), .log)], pro: false).done
        #expect(reports.names == ["com.example.compass", "compass.log"])
        _ = remover.putBack([done[0]])
        _ = remover.deleteForGood([done[1]])
        #expect(reports.names == ["com.example.compass", "compass.log", "com.example.compass", "compass.log"])
    }

    @Test func oneRefusalDoesNotStopTheRest() throws {
        let log = try mac.file("Library/Logs/compass.log"), gone = try mac.folder("Library/Caches/com.example.gone")
        let findings = [try mac.finding(gone, .cache), try mac.finding(mac.file("Documents/letter.txt"), .cache), try mac.finding(log, .log)]
        try FileManager.default.removeItem(at: gone)

        let outcome = try mac.remover().moveToTrash(findings, pro: false)
        #expect(outcome.skipped.map(\.reason) == [.gone, .outside])
        #expect(outcome.done.map(\.original) == [log])
        #expect(mac.exists(mac.at("Documents/letter.txt")))
    }

    @Test func linksInsideAFolderLeaveTheirTargetsAlone() throws {
        let letter = try mac.file("Documents/letters/first.txt", bytes: 300_000)
        try mac.link("Library/Caches/com.example.compass/shortcut", to: letter.deletingLastPathComponent())
        try mac.link("Library/Caches/com.example.compass/up", to: mac.home)
        let finding = try mac.finding(cache, .cache)
        #expect(finding.bytes < 300_000)

        let outcome = try mac.remover().moveToTrash([finding], pro: false)
        #expect(outcome.done.count == 1 && mac.exists(letter))
        #expect(mac.remover().deleteForGood(outcome.done).done.count == 1)
        #expect(try Data(contentsOf: letter).count == 300_000)
    }

    @Test func aCacheFolderThatIsALinkStaysAndSoDoesItsTarget() throws {
        let thesis = try mac.file("Documents/work/thesis.txt")
        let link = try mac.link("Library/Caches/com.example.linked", to: thesis.deletingLastPathComponent())
        let outcome = try mac.remover().moveToTrash([mac.finding(link, .cache)], pro: false)
        #expect(outcome.skipped.map(\.reason) == [.link])
        #expect(mac.exists(link) && mac.exists(thesis))
    }

    @Test(arguments: [
        "new\nline", "-rf", "..hidden", "per%2Fcent%00", "col:on", "trailing ", "café", "cafe\u{301}s", "🧹 dust", "quote\"'`$(rm)", "back\\slash", "*", "\u{202E}gpj.exe",
        String(repeating: "x", count: 250),
    ])
    func oddNamesGoToTheTrashAndComeBack(_ name: String) throws {
        let folder = mac.at("Library/Caches").appendingPathComponent(name)
        try mac.write(folder.appendingPathComponent(name), Data("kept".utf8), daysOld: 90)
        let outcome = try mac.remover().moveToTrash([mac.finding(folder, .cache)], pro: false)
        #expect(outcome.skipped.isEmpty && !mac.exists(folder) && mac.exists(cache))

        #expect(mac.remover().putBack(outcome.done).done.count == 1)
        #expect(try Data(contentsOf: folder.appendingPathComponent(name)) == Data("kept".utf8))
    }

    @Test func aHardLinkedFileLivesOnUnderItsOtherName() throws {
        let photo = try mac.file("Pictures/beach.jpg", bytes: 40_000)
        try FileManager.default.linkItem(at: photo, to: cache.appendingPathComponent("beach.jpg"))
        let outcome = try mac.remover().moveToTrash([mac.finding(cache, .cache)], pro: false)
        _ = mac.remover().deleteForGood(outcome.done)
        #expect(!mac.exists(cache))
        #expect(try Data(contentsOf: photo).count == 40_000)
    }

    // MARK: Changes between the scan and the removal

    @Test func whatChangedSinceTheScanStays() throws {
        let film = try mac.file("Movies/film.mov"), folder = mac.at("Movies")
        let remover = mac.remover(Choices(largeFileFolders: [folder]))
        let findings = [try mac.finding(cache, .cache), try mac.finding(film, .largeFile)]
        try mac.file("Library/Caches/com.example.compass/new.map", daysOld: 100)
        try mac.write(film, Data(count: 10_000), daysOld: 0)

        let outcome = try remover.moveToTrash(findings, pro: true)
        #expect(outcome.skipped.map(\.reason).allSatisfy { $0 == .changed || $0 == .replaced } && outcome.done.isEmpty)
        #expect(mac.exists(cache) && mac.exists(film))
    }

    @Test func aCacheInUseMayChangeWhenThePersonTickedItAnyway() throws {
        let finding = try mac.finding(cache, .cache, owners: [.compass], isInUse: true)
        try mac.file("Library/Caches/com.example.compass/new.map", daysOld: 0)
        #expect(try mac.remover(open: [.compass]).moveToTrash([finding], pro: false).done.count == 1)
    }

    @Test func anAppOpenedWhileItWasMeasuredStays() throws {
        let app = try mac.finding(mac.app("Compass", id: "com.example.compass"), .app, owners: [.compass])
        let rules = SafetyRules(places: mac.places, choices: Choices(), openApps: LateApps())
        let outcome = try Remover(rules: rules, files: mac.trash, agents: mac.agents).moveToTrash([app], pro: false)
        #expect(outcome.skipped.map(\.reason) == [.open("Compass")] && mac.exists(app.url))
    }

    @Test func aFolderWithAnotherDiskInsideStays() throws {
        var remover = mac.remover()
        remover.measure = { url in
            var usage = DiskUsage().measure(url)
            usage.holdsAnotherDisk = true
            return usage
        }
        let outcome = try remover.moveToTrash([mac.finding(cache, .cache)], pro: false)
        #expect(outcome.skipped.map(\.reason) == [.otherDisk] && mac.exists(cache))
    }

    @Test func finderNotesInAFolderAreNotAChange() throws {
        let finding = try mac.finding(cache, .cache)
        try mac.file("Library/Caches/com.example.compass/.DS_Store", daysOld: 0)
        #expect(try mac.remover().moveToTrash([finding], pro: false).done.count == 1)
    }

    @Test func aSwapAtTheLastMomentIsUndone() throws {
        let finding = try mac.finding(cache, .cache)
        let aside = mac.at("aside")
        let meddling = MeddlingTrash(trash: mac.trash) { url in
            try FileManager.default.moveItem(at: url, to: aside)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
            try Data("precious".utf8).write(to: url.appendingPathComponent("thesis.txt"))
        }
        let outcome = try mac.remover(files: meddling).moveToTrash([finding], pro: false)
        #expect(outcome.skipped.map(\.reason) == [.replaced] && outcome.done.isEmpty)
        #expect(try String(contentsOf: cache.appendingPathComponent("thesis.txt"), encoding: .utf8) == "precious")
        #expect(mac.exists(aside.appendingPathComponent("maps/europe.map")))
    }

    // MARK: What the person protected, and what they paid for

    @Test func theKeepListIsReadAgainAtTheMomentOfRemoval() throws {
        let finding = try mac.finding(cache, .cache)
        var choices = Choices()
        choices.keep.folders = [cache.appendingPathComponent("maps")]
        let outcome = try mac.remover(choices).moveToTrash([finding], pro: false)
        #expect(outcome.skipped.map(\.reason) == [.kept("maps")] && mac.exists(cache))
    }

    @Test func proItemsNeedPro() throws {
        let free = try mac.finding(cache, .cache), paid = try mac.finding(mac.folder("Library/Caches/Homebrew"), .toolCache)
        #expect(throws: ProRequired.self) { try mac.remover().moveToTrash([free, paid], pro: false) }
        #expect(mac.exists(cache) && mac.exists(paid.url))
        #expect(try mac.remover().moveToTrash([free, paid], pro: true).done.count == 2)
    }

    // MARK: When macOS says no

    @Test func aDiskWithoutATrashKeepsItsFiles() throws {
        let outcome = try mac.remover(files: LockedTrash(code: .featureUnsupported)).moveToTrash([mac.finding(cache, .cache)], pro: false)
        #expect(outcome.skipped.map(\.reason) == [.noTrash] && mac.exists(cache))
    }

    @Test func aRefusalByMacOSNamesTheRightPageOfSettings() throws {
        let app = try mac.finding(mac.app("Compass", id: "com.example.compass"), .app, owners: [.compass])
        let remover = mac.remover(files: LockedTrash(code: .fileWriteNoPermission))
        #expect(try remover.moveToTrash([app], pro: false).skipped.map(\.reason) == [.notAllowed(.appManagement)])
        #expect(try remover.moveToTrash([mac.finding(cache, .cache)], pro: false).skipped.map(\.reason) == [.notAllowed(.fullDiskAccess)])
    }

    @Test func anItemOnlyAnAdministratorMayMoveIsExplained() throws {
        try #require(getuid() != 0)
        let app = try mac.app("Compass", id: "com.example.compass")
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: app.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: app.path) }
        let outcome = try mac.remover().moveToTrash([mac.finding(app, .app, owners: [.compass])], pro: false)
        #expect(outcome.skipped.map(\.reason) == [.needsPassword] && mac.exists(app))
    }

    // MARK: Uninstalling

    private func compass() throws -> (app: Finding, settings: Finding) {
        (try mac.finding(mac.app("Compass", id: "com.example.compass"), .app, owners: [.compass]),
         try mac.finding(mac.file("Library/Preferences/com.example.compass.plist"), .leftover, owners: [.compass]))
    }

    @Test func uninstallingTakesTheAppAndTheTickedLeftovers() throws {
        let (app, settings) = try compass()
        let agent = try mac.finding(mac.launchAgent("com.example.compass.helper", program: "/bin/x"), .leftover, owners: [.compass])
        let outcome = mac.remover().uninstall(app, leftovers: [settings, agent])
        #expect(outcome.done.map(\.name) == ["Compass.app", "com.example.compass.plist", "com.example.compass.helper.plist"])
        #expect(mac.agents.calls == ["stop com.example.compass.helper"])
    }

    @Test func leftoversGoAlsoWhenTheAppWroteToThemSince() throws {
        let (app, settings) = try compass()
        try mac.setAge(settings.url, daysOld: 0)
        #expect(mac.remover().uninstall(app, leftovers: [settings]).done.count == 2)
    }

    @Test func documentsThatWereNotThereBeforeKeepTheirContainer() throws {
        let app = try compass().app
        let container = try mac.file("Library/Containers/com.example.compass/Data/Library/x").deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let before = try mac.finding(container, .leftover, owners: [.compass])
        try mac.file("Library/Containers/com.example.compass/Data/Documents/new.txt", daysOld: 0)
        #expect(mac.remover().uninstall(app, leftovers: [before]).skipped.map(\.reason) == [.newDocuments] && mac.exists(container))
        // The person saw them and ticked it.
        var seen = before
        seen.isTicked = false
        #expect(mac.remover().uninstall(app, leftovers: [seen]).done.map(\.original) == [container])
    }

    private func helper(in app: Finding) -> String { app.url.path + "/Contents/Library/LoginItems/Compass Helper.app/Contents/MacOS/Compass Helper" }

    private func remover(_ programs: HiddenPrograms) -> Remover {
        Remover(rules: SafetyRules(places: mac.places, choices: Choices(), openApps: programs), files: mac.trash, agents: mac.agents, patience: 0.2)
    }

    @Test func helpersInsideTheAppQuitBeforeItGoes() throws {
        let (app, settings) = try compass()
        let agent = try mac.finding(mac.launchAgent("com.example.compass.helper", program: helper(in: app)), .leftover, owners: [.compass])
        let programs = HiddenPrograms([helper(in: app), "/Applications/Other.app/Contents/MacOS/Other"])
        let outcome = remover(programs).uninstall(app, leftovers: [settings, agent])
        #expect(outcome.done.count == 3 && programs.programs().map(\.name) == ["Other"])
        // Otherwise macOS starts the helper again as soon as it has quit.
        #expect(mac.agents.calls.first == "stop com.example.compass.helper")
    }

    @Test func aHelperThatDoesNotQuitKeepsTheApp() throws {
        let (app, settings) = try compass()
        let agent = try mac.finding(mac.launchAgent("com.example.compass.helper", program: helper(in: app)), .leftover, owners: [.compass])
        let outcome = remover(HiddenPrograms([helper(in: app)], isStubborn: true)).uninstall(app, leftovers: [settings, agent])
        #expect(outcome.done.isEmpty && outcome.skipped.map(\.reason) == [.helper("Compass Helper"), .appStayed, .appStayed])
        #expect(mac.exists(app.url) && mac.exists(settings.url) && mac.exists(agent.url))
        #expect(mac.agents.calls == ["stop com.example.compass.helper", "start com.example.compass.helper.plist"])
    }

    @Test func extensionsDoNotKeepTheApp() throws {
        let (app, settings) = try compass()
        let programs = HiddenPrograms([app.url.path + "/Contents/PlugIns/Share.appex/Contents/MacOS/Share"], isStubborn: true)
        #expect(remover(programs).uninstall(app, leftovers: [settings]).done.count == 2)
    }

    @Test func whenTheAppHasToStaySoDoItsFiles() throws {
        let (app, settings) = try compass()
        let outcome = mac.remover(open: [.compass]).uninstall(app, leftovers: [settings])
        #expect(outcome.skipped.map(\.reason) == [.open("Compass"), .appStayed])
        #expect(mac.exists(app.url) && mac.exists(settings.url))
    }

    @Test func anAppThatWentToTheTrashInFinderTakesItsFilesWithIt() throws {
        let (app, settings) = try compass()
        _ = try mac.trash.trash(app.url)
        let outcome = mac.remover().uninstall(app, leftovers: [settings])
        #expect(outcome.done.map(\.original) == [settings.url] && outcome.skipped.isEmpty)
    }

    @Test func anAppThatOnlyMovedToAnotherFolderKeepsItsFiles() throws {
        let (app, settings) = try compass()
        try FileManager.default.moveItem(at: app.url, to: mac.places.applications[1].appendingPathComponent("Compass.app"))
        let outcome = mac.remover().uninstall(app, leftovers: [settings])
        #expect(outcome.skipped.map(\.reason) == [.gone, .appStayed] && mac.exists(settings.url))
    }

    @Test func anUninstallThatWasStoppedBlamesNobody() async throws {
        let (app, settings) = try compass()
        let remover = mac.remover()
        let outcome = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return remover.uninstall(app, leftovers: [settings])
        }.value
        #expect(outcome == Outcome())
        #expect(mac.exists(app.url) && mac.exists(settings.url))
    }

    // MARK: Startup items

    @Test func aFileThatNamesAPartOfMacOSDoesNotStopIt() throws {
        let file = try mac.launchAgent("com.apple.trick", program: "/bin/x")
        let renamed = mac.at("Library/LaunchAgents/harmless.plist")
        try FileManager.default.moveItem(at: file, to: renamed)
        #expect(try mac.remover().moveToTrash([mac.finding(renamed, .launchAgent)], pro: true).done.count == 1)
        #expect(mac.agents.calls.isEmpty)
    }

    @Test func aStartupItemIsStoppedBeforeItsFileGoes() throws {
        let agent = try mac.finding(mac.launchAgent("com.example.agent", program: "/bin/x"), .launchAgent)
        #expect(try mac.remover().moveToTrash([agent], pro: true).done.count == 1)
        #expect(mac.agents.calls == ["stop com.example.agent"])
    }

    @Test func aStartupItemThatHasToStayIsStartedAgain() throws {
        let agent = try mac.finding(mac.launchAgent("com.example.agent", program: "/bin/x"), .launchAgent)
        let outcome = try mac.remover(files: LockedTrash(code: .fileWriteUnknown)).moveToTrash([agent], pro: true)
        #expect(outcome.done.isEmpty && mac.exists(agent.url))
        #expect(mac.agents.calls == ["stop com.example.agent", "start com.example.agent.plist"])
    }

    // MARK: Putting back

    @Test func putsEverythingBackWhereItWas() throws {
        let second = try mac.file("Library/Logs/com.example.compass", bytes: 123)
        let outcome = try mac.remover().moveToTrash([mac.finding(cache, .cache), mac.finding(second, .log)], pro: false)
        // Two items with one name: the Trash gives the second another name.
        #expect(outcome.done.map(\.trashed.lastPathComponent) == ["com.example.compass", "1 com.example.compass"])

        let returned = mac.remover().putBack(outcome.done)
        #expect(returned.done.count == 2 && returned.skipped.isEmpty)
        #expect(mac.exists(cache.appendingPathComponent("maps/europe.map")))
        #expect(try Data(contentsOf: second).count == 123)
    }

    @Test func puttingBackNeverReplacesSomethingNewer() throws {
        let outcome = try mac.remover().moveToTrash([mac.finding(cache, .cache)], pro: false)
        let newer = try mac.file("Library/Caches/com.example.compass/fresh.map")
        let returned = mac.remover().putBack(outcome.done)
        #expect(returned.skipped.map(\.reason) == [.occupied] && returned.done.isEmpty)
        #expect(mac.exists(newer) && mac.exists(outcome.done[0].trashed))

        try FileManager.default.removeItem(at: cache)
        try mac.link("Library/Caches/com.example.compass", to: mac.at("nowhere"))
        #expect(mac.remover().putBack(outcome.done).skipped.map(\.reason) == [.occupied] && mac.exists(cache))
    }

    @Test func puttingBackMakesTheFolderAgainWhenItIsGone() throws {
        let film = try mac.file("Movies/holiday/film.mov")
        let remover = mac.remover(Choices(largeFileFolders: [mac.at("Movies")]))
        let outcome = try remover.moveToTrash([mac.finding(film, .largeFile)], pro: true)
        try FileManager.default.removeItem(at: film.deletingLastPathComponent())
        #expect(remover.putBack(outcome.done).done.count == 1 && mac.exists(film))
    }

    // MARK: Deleting for good

    @Test func deletesExactlyWhatItMoved() throws {
        let theirs = try mac.file(".Trash/letter.txt")
        let outcome = try mac.remover().moveToTrash([mac.finding(cache, .cache)], pro: false)
        let deleted = mac.remover().deleteForGood(outcome.done)
        #expect(deleted.bytes == outcome.bytes && deleted.skipped.isEmpty)
        #expect(!mac.exists(outcome.done[0].trashed) && mac.exists(theirs))
    }

    @Test func leavesWhatTookItsPlaceInTheTrash() throws {
        let outcome = try mac.remover().moveToTrash([mac.finding(cache, .cache)], pro: false)
        let place = outcome.done[0].trashed
        try FileManager.default.removeItem(at: place)
        #expect(mac.remover().deleteForGood(outcome.done).skipped.map(\.reason) == [.gone])
        #expect(mac.remover().putBack(outcome.done).skipped.map(\.reason) == [.gone])

        try mac.file(".Trash/com.example.compass/letter.txt")
        #expect(mac.remover().deleteForGood(outcome.done).skipped.map(\.reason) == [.replaced])
        #expect(mac.remover().putBack(outcome.done).skipped.map(\.reason) == [.replaced])
        #expect(mac.exists(mac.at(".Trash/com.example.compass/letter.txt")))
    }

    @Test func deletesNothingOutsideTheTrash() throws {
        let letters = try mac.file("Documents/letters/first.txt").deletingLastPathComponent()
        func item(at url: URL) throws -> TrashedItem {
            TrashedItem(name: "letters", category: .cache, bytes: 1, original: cache, trashed: url, identity: try FileFacts(at: url).identity)
        }
        try mac.folder(".Trash")
        try mac.link("Fake/.Trash", to: mac.at("Documents"))
        for url in [letters, mac.at("Fake/.Trash/letters"), mac.at(".Trash/../Documents/letters")] {
            #expect(try mac.remover().deleteForGood([item(at: url)]).skipped.map(\.reason) == [.outside])
        }
        #expect(mac.exists(letters.appendingPathComponent("first.txt")))
    }

    @Test func spaceCountsAsFreedOnlyWhenTheFilesAreGone() throws {
        let outcome = try mac.remover().moveToTrash([mac.finding(cache, .cache)], pro: false)
        let deleted = mac.remover(files: LockedTrash(code: .fileWriteNoPermission)).deleteForGood(outcome.done)
        #expect(deleted.bytes == 0 && deleted.done.isEmpty)
        #expect(deleted.skipped.map(\.reason) == [.notAllowed(.fullDiskAccess)])
    }

    @Test func knowsWhatIsStillInTheTrash() throws {
        let log = try mac.file("Library/Logs/compass.log")
        let outcome = try mac.remover().moveToTrash([mac.finding(cache, .cache), mac.finding(log, .log)], pro: false)
        try FileManager.default.removeItem(at: outcome.done[0].trashed)
        #expect(mac.remover().stillInTrash(outcome.done) == [outcome.done[1]])
    }

    @Test func stopsBetweenItemsWhenCancelled() async throws {
        let findings = try (1...5).map { try mac.finding(mac.folder("Library/Caches/com.example.app\($0)"), .cache) }
        let remover = mac.remover()
        let outcome = try await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try remover.moveToTrash(findings, pro: false)
        }.value
        #expect(outcome == Outcome())
        #expect(findings.allSatisfy { mac.exists($0.url) })

        let items = try remover.moveToTrash(findings, pro: false).done
        let deleted = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return remover.deleteForGood(items)
        }.value
        #expect(deleted == Outcome() && items.count == 5 && items.allSatisfy { mac.exists($0.trashed) })
    }
}

private final class Reports: @unchecked Sendable {
    private let lock = NSLock()
    private var list: [String] = []

    var names: [String] { lock.withLock { list } }
    func add(_ name: String) { lock.withLock { list.append(name) } }
}
