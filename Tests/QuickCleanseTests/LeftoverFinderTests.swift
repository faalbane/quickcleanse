import Foundation
import Testing
@testable import QuickCleanse

@Suite struct LeftoverFinderTests {
    let mac: MadeUpMac

    init() throws {
        mac = try MadeUpMac()
        try mac.app("Compass", id: "com.example.compass")
    }

    /// - Parameter elsewhere: apps in other folders that macOS knows, by ID.
    private func leftovers(
        of id: String = "com.example.compass", groups: [String: [String]] = [:], choices: Choices = Choices(), open: [AppRef] = [], elsewhere: [String: URL] = [:]
    ) throws -> [Finding] {
        let apps = AppCatalog.apps(in: mac.places.applications)
        let app = try #require(apps.first { $0.ref.bundleID == id })
        return LeftoverFinder(places: mac.places, rules: mac.rules(choices, open: open), apps: apps, groupsOfApp: { groups[$0.lastPathComponent] ?? [] }, appWithID: { elsewhere[$0] })
            .leftovers(of: app)
    }

    private func names(_ findings: [Finding]) -> [String] {
        findings.map { Paths.parts($0.url.path).suffix(2).joined(separator: "/") }.sorted()
    }

    @Test func findsWhatCarriesTheIDOfTheApp() throws {
        for path in [
            "Library/Application Support/com.example.compass/db", "Library/Caches/com.example.compass/x", "Library/Preferences/com.example.compass.plist",
            "Library/Preferences/ByHost/com.example.compass.0F1E.plist", "Library/Containers/com.example.compass/x",
            "Library/Saved Application State/com.example.compass.savedState/x", "Library/HTTPStorages/com.example.compass/x",
        ] { try mac.file(path) }
        for path in [
            "Library/Application Support/Compass/db", "Library/Preferences/com.example.compassion.plist", "Library/Preferences/com.example.plist",
            "Library/Other/com.example.compass/x", "Documents/com.example.compass/x",
        ] { try mac.file(path) }
        #expect(names(try leftovers()) == [
            "Application Support/com.example.compass", "ByHost/com.example.compass.0F1E.plist", "Caches/com.example.compass", "Containers/com.example.compass",
            "HTTPStorages/com.example.compass", "Preferences/com.example.compass.plist", "Saved Application State/com.example.compass.savedState",
        ])
        #expect(try leftovers().allSatisfy { $0.isTicked && $0.category == .leftover })
    }

    @Test func leavesTheFilesOfAnAppWithALongerID() throws {
        try mac.app("Compass Canary", id: "com.example.compass.canary")
        try mac.file("Library/Preferences/com.example.compass.plist")
        try mac.file("Library/Preferences/com.example.compass.canary.plist")
        #expect(names(try leftovers()) == ["Preferences/com.example.compass.plist"])
        #expect(names(try leftovers(of: "com.example.compass.canary")) == ["Preferences/com.example.compass.canary.plist"])
    }

    private static let beta = AppRef(bundleID: "com.example.compass.beta", name: "Compass Beta")

    private func filesOfBothCompasses() throws {
        for id in ["com.example.compass", "com.example.compass.beta"] {
            try mac.file("Library/Preferences/\(id).plist")
            try mac.file("Library/Application Support/\(id)/db")
            try mac.launchAgent("\(id).updater", program: "/usr/bin/true")
        }
    }

    private static let filesOfCompass = ["Application Support/com.example.compass", "LaunchAgents/com.example.compass.updater.plist", "Preferences/com.example.compass.plist"]

    @Test func leavesTheFilesOfAnOpenAppInAnotherFolder() throws {
        try filesOfBothCompasses()
        #expect(names(try leftovers(open: [Self.beta])) == Self.filesOfCompass)
    }

    @Test func leavesTheFilesOfAClosedAppInAnotherFolder() throws {
        try filesOfBothCompasses()
        #expect(names(try leftovers(elsewhere: [Self.beta.bundleID: mac.at("Tools/Compass Beta.app")])) == Self.filesOfCompass)
    }

    @Test(arguments: [true, false]) func aHelperInsideTheAppIsAPartOfIt(isOpen: Bool) throws {
        try filesOfBothCompasses()
        try mac.file("Library/Group Containers/TEAM.compass/x")
        let helper = mac.places.applications[0].appendingPathComponent("Compass.app/Contents/Library/LoginItems/Beta.app")
        let groups = ["Compass.app": ["TEAM.compass"], "Beta.app": ["TEAM.compass"]]
        #expect(try leftovers(groups: groups, open: isOpen ? [Self.beta] : [], elsewhere: [Self.beta.bundleID: helper]).count == 7)
    }

    @Test func anAppOpenedAfterTheLookKeepsItsFiles() throws {
        try filesOfBothCompasses()
        let app = try mac.finding(mac.places.applications[0].appendingPathComponent("Compass.app"), .app, owners: [.compass])
        let outcome = mac.remover(open: [Self.beta]).uninstall(app, leftovers: try leftovers())
        #expect(outcome.done.count == 4 && outcome.skipped.count == 3)
        #expect(outcome.skipped.allSatisfy { $0.reason == .open("Compass Beta") && $0.url.path.contains("compass.beta") })
    }

    @Test func documentsAndSharedDataStartUnticked() throws {
        try mac.file("Library/Containers/com.example.compass/Data/Documents/Linux.utm/Data/disk.img", daysOld: 0)
        try mac.file("Library/Containers/com.example.compass.widget/Data/Documents/.DS_Store")
        try mac.file("Library/Containers/com.example.compass.widget/Data/Library/x")
        try mac.file("Library/Group Containers/TEAM.compass/notes.sqlite")
        try mac.file("Library/Preferences/com.example.compass.plist")
        let found = try leftovers(groups: ["Compass.app": ["TEAM.compass"]])
        let unticked = found.filter { !$0.isTicked }
        #expect(names(unticked) == ["Containers/com.example.compass", "Group Containers/TEAM.compass"])
        #expect(unticked.allSatisfy { $0.why.contains("documents") })
        #expect(names(found.filter(\.isTicked)) == ["Containers/com.example.compass.widget", "Preferences/com.example.compass.plist"])
    }

    @Test func aSecondCopyOfTheAppKeepsTheFiles() throws {
        try mac.app("Compass old", id: "com.example.compass", in: mac.places.applications[1])
        try mac.file("Library/Preferences/com.example.compass.plist")
        #expect(try leftovers().isEmpty)
    }

    @Test func groupContainersComeFromTheEntitlementsAndAreNotSharedWithOthers() throws {
        try mac.app("Easel", id: "com.example.easel")
        for name in ["ABCDE12345.compass", "ABCDE12345.shared", "ABCDE12345.other"] { try mac.file("Library/Group Containers/\(name)/x") }
        let groups = ["Compass.app": ["ABCDE12345.compass", "ABCDE12345.shared", "../../Documents", ""], "Easel.app": ["ABCDE12345.shared"]]
        #expect(names(try leftovers(groups: groups)) == ["Group Containers/ABCDE12345.compass"])
    }

    @Test func aFolderSharedWithAnOpenAppInAnotherFolderStays() throws {
        try mac.file("Library/Group Containers/ABCDE12345.shared/x")
        let groups = ["Compass.app": ["ABCDE12345.shared"], "Easel.app": ["ABCDE12345.shared"]]
        let easel = AppRef(bundleID: "com.example.easel", name: "Easel")
        #expect(try leftovers(groups: groups).count == 1)
        #expect(try leftovers(groups: groups, open: [easel], elsewhere: [easel.bundleID: mac.at("Tools/Easel.app")]).isEmpty)
    }

    @Test func findsLaunchAgentsThatPointIntoTheApp() throws {
        let app = mac.places.applications[0].appendingPathComponent("Compass.app")
        try mac.launchAgent("com.other.name", program: app.appendingPathComponent("Contents/MacOS/Compass").path)
        try mac.launchAgent("com.example.compass.updater", program: "/usr/bin/true")
        try mac.launchAgent("com.example.unrelated", program: app.path + " 2.app/Contents/MacOS/x")
        try mac.launchAgent("com.apple.trick", program: app.appendingPathComponent("Contents/MacOS/Compass").path)
        #expect(names(try leftovers()) == ["LaunchAgents/com.example.compass.updater.plist", "LaunchAgents/com.other.name.plist"])
    }

    @Test func aKeptAppHasNoLeftovers() throws {
        try mac.file("Library/Preferences/com.example.compass.plist")
        var choices = Choices()
        choices.keep.apps = [.compass]
        #expect(try leftovers(choices: choices).isEmpty)
    }
}
