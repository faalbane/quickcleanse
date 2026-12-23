import Foundation
import Testing
@testable import QuickCleanse

@Suite struct BundleIDTests {
    @Test(arguments: ["com.example.compass", "COM.Example.Compass", "com.example.compass.plist", "com.example.compass.helper", "com.example.compass.savedState"])
    func anIDOwnsItselfAndWhatFollowsItsDot(_ item: String) {
        #expect(BundleID.owns("com.example.compass", itemNamed: item))
    }

    @Test(arguments: ["com.example.compass2", "com.example.compassion.plist", "com.example", "com", "", "Compass", "org.com.example.compass"])
    func anIDOwnsNothingElse(_ item: String) {
        #expect(!BundleID.owns("com.example.compass", itemNamed: item))
    }

    @Test func aShortIDDoesNotClaimAWholeCompany() {
        #expect(!BundleID.owns("com.example", itemNamed: "com.example.compass"))
        #expect(!BundleID.owns("com.example", itemNamed: "com.example.compass.plist"))
        #expect(BundleID.owns("io.easel", itemNamed: "io.easel"))
        #expect(BundleID.owns("io.easel", itemNamed: "io.easel.plist"))
        #expect(BundleID.owns("io.easel", itemNamed: "io.easel.savedState"))
    }

    @Test(arguments: ["", ".", "..", "com", "com.", ".com", "com..example.app", "../../Documents", "com.example/app.x", "com.exa mple.app", "Documents"])
    func anIDThatIsNotOneOwnsNothing(_ id: String) {
        #expect(!BundleID.owns(id, itemNamed: id))
        #expect(!BundleID.owns(id, itemNamed: id + ".plist"))
        #expect(!BundleID.owns(id, itemNamed: "Documents"))
    }

    @Test func knowsWhatIsApples() {
        #expect(BundleID.isApple("com.apple.Safari") && BundleID.isApple("COM.APPLE.bird") && BundleID.isApple("com.apple"))
        #expect(BundleID.isApple("group.com.apple.notes") && BundleID.isApple("ABCDE12345.groups.com.apple.podcasts"))
        #expect(!BundleID.isApple("com.applesauce.app") && !BundleID.isApple("com.example.apple") && !BundleID.isApple("Apple"))
    }
}

@Suite struct OwnerIndexTests {
    let index = OwnerIndex(apps: [
        AppRef(bundleID: "com.example.compass", name: "Compass"),
        AppRef(bundleID: "com.example.compass.canary", name: "Compass Canary"),
        AppRef(bundleID: "com.northlight.browser", name: "Northlight"),
        AppRef(bundleID: "com.northlight.drive", name: "Northlight Drive"),
        AppRef(bundleID: "org.easel.app", name: "Easel Studio"),
    ])

    @Test func theLongestIDWins() {
        #expect(index.owners(ofItemNamed: "com.example.compass.plist").map(\.name) == ["Compass"])
        #expect(index.owners(ofItemNamed: "com.example.compass.canary.plist").map(\.name) == ["Compass Canary"])
        #expect(index.owners(ofItemNamed: "com.example.compass.updates").map(\.name) == ["Compass"])
    }

    @Test func aNameOrACompanyFolderFindsItsApps() {
        #expect(index.owners(ofItemNamed: "easel studio").map(\.name) == ["Easel Studio"])
        #expect(index.owners(ofItemNamed: "Northlight").map(\.name) == ["Northlight"])
        #expect(index.owners(ofItemNamed: "Example").map(\.name) == ["Compass", "Compass Canary"])
        #expect(index.owners(ofItemNamed: "Unheard Of").isEmpty)
        #expect(index.owners(ofItemNamed: "com").isEmpty)
    }
}

@Suite struct AppCatalogTests {
    @Test func listsInstalledAppsAtAnyUsualDepth() throws {
        let mac = try MadeUpMac()
        let folder = mac.places.applications[0]
        try mac.app("Compass", id: "com.example.compass")
        try mac.app("Easel", id: "com.example.easel", in: folder.appendingPathComponent("Example Suite 2026"))
        try mac.app("Daybook", id: "com.example.daybook", in: mac.places.applications[1])
        try mac.app("Pages", id: "com.apple.iWork.Pages")
        try mac.app("QuickCleanse", id: "co.nextuptechnologies.quickcleanse")
        try mac.app("Helper", id: "com.example.helper", in: folder.appendingPathComponent("Compass.app/Contents/Library"))
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Broken.app"), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent("Shortcut.app"), withDestinationURL: folder.appendingPathComponent("Compass.app"))

        let apps = AppCatalog.apps(in: mac.places.applications)
        #expect(apps.map(\.ref.name) == ["Compass", "Daybook", "Easel"])
        #expect(apps.first?.ref.bundleID == "com.example.compass" && apps.first?.version == "2.1")
    }
}
