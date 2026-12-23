import Foundation
import Testing
@testable import QuickCleanse

@Suite struct DeveloperScannerTests {
    let mac: MadeUpMac

    init() throws { mac = try MadeUpMac() }

    private func scan(_ choices: Choices = Choices(), open: [AppRef] = [], simulators: [Simulator] = []) -> [Finding] {
        found { DeveloperScanner(places: mac.places, rules: mac.rules(choices, open: open), now: Date(), unavailableSimulators: { simulators }).scan($0) }
    }

    @Test func buildsOfProjectsNotTouchedForAWeekAreTicked() throws {
        try mac.file("Library/Developer/Xcode/DerivedData/Compass-abcdefghijklmnopqrstuvwxyzab/Build/x", daysOld: 8)
        try mac.file("Library/Developer/Xcode/DerivedData/Easel-bbcdefghijklmnopqrstuvwxyzab/Build/x", daysOld: 2)
        try mac.file("Library/Developer/Xcode/DerivedData/ModuleCache.noindex/x", daysOld: 30)
        let builds = scan()
        #expect(builds.map(\.name) == ["Compass", "Easel", "ModuleCache (all projects)"])
        #expect(builds.map(\.isTicked) == [true, false, true])
    }

    @Test func nothingOfXcodesIsTickedWhileXcodeIsOpen() throws {
        try mac.file("Library/Developer/Xcode/DerivedData/Compass-abcdefghijklmnopqrstuvwxyzab/x", daysOld: 100)
        try mac.file("Library/Developer/Xcode/iOS DeviceSupport/17.0 (21A328)/x", daysOld: 100)
        try mac.file("Library/Developer/Xcode/iOS DeviceSupport/18.1 (22B83)/x", daysOld: 100)
        #expect(scan(open: [.xcode]).allSatisfy { !$0.isTicked && $0.isInUse })
    }

    @Test func onlyOldArchivesAreListedAndNeverTicked() throws {
        try mac.file("Library/Developer/Xcode/Archives/2025-01-02/Compass 02-01-2025.xcarchive/Info.plist", daysOld: 200)
        try mac.file("Library/Developer/Xcode/Archives/2026-01-02/Easel.xcarchive/Info.plist", daysOld: 20)
        let archives = scan()
        #expect(archives.map(\.name) == ["Compass 02-01-2025"] && archives.map(\.isTicked) == [false])
    }

    @Test func theNewestDeviceSupportOfEachKindStaysUnticked() throws {
        for name in ["iOS DeviceSupport/9.3 (13E230)", "iOS DeviceSupport/iPhone17,1 26.2 (23C55)", "iOS DeviceSupport/iPhone15,2 18.10 (22B83)", "watchOS DeviceSupport/11.0 (22R349)"] {
            try mac.file("Library/Developer/Xcode/\(name)/x")
        }
        let ticked = Dictionary(uniqueKeysWithValues: scan().map { ($0.name, $0.isTicked) })
        #expect(ticked == ["iOS 9.3 (13E230)": true, "iOS 18.10 (22B83), iPhone15,2": true, "iOS 26.2 (23C55), iPhone17,1": false, "watchOS 11.0 (22R349)": false])
    }

    @Test func unavailableSimulatorsAreFoundByTheirID() throws {
        let ids = ["0F1E2D3C-0000-4000-8000-ABCDEF012345", "0F1E2D3C-0000-4000-8000-ABCDEF099999"]
        for id in ids { try mac.file("Library/Developer/CoreSimulator/Devices/\(id)/data/x") }
        let list = [Simulator(udid: ids[0], name: "iPhone 14"), Simulator(udid: "../../../../Documents", name: "bad"), Simulator(udid: "gone", name: "gone")]
        #expect(scan(simulators: list).map(\.name) == ["iPhone 14"])
        #expect(scan(simulators: list).map(\.isTicked) == [true])
    }

    @Test func toolCachesAreFoundWhereTheToolsKeepThem() throws {
        try mac.file(".npm/_cacache/x", bytes: 2_000_000)
        try mac.file(".npm/_logs/x", bytes: 2_000_000)
        try mac.file("Library/Caches/Homebrew/x", bytes: 2_000_000, daysOld: 0.1)
        try mac.file("Library/Caches/npm/x", bytes: 2_000_000)
        let caches = scan()
        #expect(caches.map(\.name) == ["Homebrew downloads", "npm"])
        #expect(caches.map(\.isTicked) == [false, true])
        #expect(caches.last?.url.path == mac.at(".npm/_cacache").path)
    }

    @Test func readsTheListOfUnavailableSimulators() throws {
        let json = """
        {"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-16-0": [
          {"udid": "A", "name": "iPhone 14", "isAvailable": false, "state": "Shutdown", "availabilityError": "runtime profile not found"},
          {"udid": "B", "name": "iPad", "isAvailable": true, "state": "Shutdown"}],
         "com.apple.CoreSimulator.SimRuntime.tvOS-17-0": []}}
        """
        #expect(try Simulator.unavailable(in: Data(json.utf8)) == [Simulator(udid: "A", name: "iPhone 14")])
        #expect(throws: (any Error).self) { try Simulator.unavailable(in: Data("xcrun: error".utf8)) }
    }
}

@Suite struct ProjectScannerTests {
    let mac: MadeUpMac
    let choices: Choices

    init() throws {
        mac = try MadeUpMac()
        choices = Choices(projectFolders: [try mac.folder("Code")])
    }

    private func scan(_ choices: Choices? = nil) -> [Finding] {
        found { ProjectScanner(rules: mac.rules(choices ?? self.choices), now: Date()).scan($0) }
    }

    @Test func onlyProjectsNotTouchedFor60DaysAreFound() throws {
        for (name, age) in [("old", 61.0), ("new", 59.0)] {
            try mac.file("Code/\(name)/package.json", daysOld: 400)
            try mac.file("Code/\(name)/src/deep/index.js", daysOld: age)
            try mac.file("Code/\(name)/node_modules/lib/index.js", daysOld: 5)
        }
        let found = scan()
        #expect(found.map(\.name) == ["old"])
        #expect(found.map { Paths.resolved($0.url.path) } == [Paths.resolved(mac.at("Code/old/node_modules").path)])
        #expect(found.allSatisfy { $0.isTicked })
    }

    @Test func aFolderInAProjectThatIsAliveIsLeftAlone() throws {
        try mac.file("Code/mono/.git/HEAD", daysOld: 400)
        try mac.file("Code/mono/package.json", daysOld: 400)
        try mac.file("Code/mono/packages/active/index.js", daysOld: 1)
        try mac.file("Code/mono/packages/idle/package.json", daysOld: 400)
        try mac.file("Code/mono/packages/idle/node_modules/x", daysOld: 400)
        #expect(scan().isEmpty)
    }

    @Test func modulesWithoutAPackageFileCannotBeInstalledAgain() throws {
        try mac.file("Code/old/node_modules/x")
        #expect(scan().isEmpty)
    }

    @Test func onlyTheOutermostFolderCounts() throws {
        try mac.file("Code/old/package.json")
        try mac.file("Code/old/node_modules/a/package.json")
        try mac.file("Code/old/node_modules/a/node_modules/b/x")
        #expect(scan().map { Paths.resolved($0.url.path) } == [Paths.resolved(mac.at("Code/old/node_modules").path)])
    }

    @Test func staysOutOfApps() throws {
        for folder in ["Applications", "Downloads", "Code/editor/dist"] {
            try mac.file("\(folder)/Compass.app/Contents/Resources/app/package.json")
            try mac.file("\(folder)/Compass.app/Contents/Resources/app/node_modules/x")
        }
        #expect(scan(Choices(projectFolders: [mac.home])).isEmpty)
    }

    @Test func looksOnlyInChosenFoldersAndNeverInDocuments() throws {
        for place in ["Elsewhere", "Documents", "Library/x", "Code/.hidden"] {
            try mac.file("\(place)/old/package.json")
            try mac.file("\(place)/old/node_modules/x")
        }
        #expect(scan().isEmpty)
        #expect(scan(Choices(projectFolders: [mac.at("Documents")])).isEmpty)
        #expect(scan(Choices(projectFolders: [mac.home])).map(\.name) == ["old"])
        #expect(scan(Choices(projectFolders: [mac.home])).first?.url.path.hasSuffix("/Elsewhere/old/node_modules") == true)
    }
}
