import Foundation
import Testing
@testable import QuickCleanse

@MainActor
@Suite struct PreferencesTests {
    let defaults = MemoryDefaults()

    @Test func everythingComesBack() {
        let saved = Preferences(defaults: defaults)
        saved.choices = Choices(
            keep: KeepList(apps: [.compass], folders: [URL(fileURLWithPath: "/x/Keep me")]),
            projectFolders: [URL(fileURLWithPath: "/x/Code")], largeFileFolders: [URL(fileURLWithPath: "/x/Movies")]
        )
        saved.showsMenuBarIcon = false
        saved.hasSeenWelcome = true

        let loaded = Preferences(defaults: defaults)
        #expect(loaded.choices == saved.choices)
        #expect(!loaded.showsMenuBarIcon && loaded.hasSeenWelcome)
    }

    @Test func startsWithAnEmptyKeepListAndTheMenuBarIcon() {
        let new = Preferences(defaults: defaults)
        #expect(new.choices == Choices() && new.showsMenuBarIcon && !new.hasSeenWelcome)
    }

    @Test func oneDamagedSettingDoesNotTakeTheOthersWithIt() {
        defaults.set("not a list", forKey: "keepApps")
        defaults.set(["/x/Movies", "relative"], forKey: "largeFileFolders")
        defaults.set(true, forKey: "hasSeenWelcome")
        let loaded = Preferences(defaults: defaults)
        #expect(loaded.choices.keep.apps.isEmpty && loaded.hasSeenWelcome)
        #expect(loaded.choices.largeFileFolders.map(\.path) == ["/x/Movies"])
    }

    // MARK: The first QuickCleanse

    private func adoptOldSettings(_ json: String) -> Preferences {
        defaults.set(Data(json.utf8), forKey: OldSettings.key)
        let preferences = Preferences(defaults: defaults)
        OldSettings.carryOver(in: defaults, to: preferences) {
            [AppRef(bundleID: "com.example.browser", name: "Compass Browser"), AppRef(bundleID: "com.example.arc", name: "Archiver"), AppRef(bundleID: "com.example.easel", name: "Easel")]
        }
        return preferences
    }

    @Test func keepsTheAppsTheOldVersionProtectedIfTheyAreInstalled() {
        let preferences = adoptOldSettings(#"{"protectedApps": ["compass", "Arc", "Never Installed", ""], "protectedChromeDomains": ["example.com"], "customX": 40, "customY": 60.5}"#)
        #expect(preferences.choices.keep.apps.map(\.name) == ["Compass Browser"])
        #expect(defaults.string(forKey: FloatingButton.positionKey) == NSStringFromPoint(CGPoint(x: 40, y: 60.5)))
        #expect(defaults.data(forKey: OldSettings.key) == nil)
        #expect(Preferences(defaults: defaults).choices.keep.apps.map(\.name) == ["Compass Browser"])
    }

    @Test func damagedOldSettingsAreDropped() {
        #expect(adoptOldSettings("{").choices == Choices())
        #expect(defaults.data(forKey: OldSettings.key) == nil)
    }

    @Test func aNewerPlaceOfTheButtonWins() {
        defaults.set("{1, 2}", forKey: FloatingButton.positionKey)
        _ = adoptOldSettings(#"{"customX": 40, "customY": 60}"#)
        #expect(defaults.string(forKey: FloatingButton.positionKey) == "{1, 2}")
    }

    // MARK: Pro

    @Test func proIsOffWithoutAKeyAndWithAWrongOne() {
        let license = LicenseStore(product: .quickCleanse, defaults: defaults)
        let pro = ProAccess(license: license)
        #expect(!pro.isPro)
        #expect(!license.activate("NEXTUP-CLEAN-XXXX-XXXX-XXXX") && !pro.isPro)
        #expect(ProAccess(license: license, isIncluded: true).isPro)
    }

    // MARK: Starting

    @Test func opensTheSectionThatWasAskedFor() {
        #expect(LaunchOptions(["app", "--demo", "--section", "large-files"]).section == .largeFiles)
        #expect(LaunchOptions(["app", "--section", "Startup", "--pro"]).section == .startup)
        #expect(LaunchOptions(["app", "--section", "Startup", "--pro"]).hasPro)
        #expect(LaunchOptions(["app", "--section", "nonsense"]).section == nil)
        #expect(LaunchOptions(["app", "--section"]).section == nil)
        #expect(!LaunchOptions(["app"]).hasPro)
    }
}

@Suite struct WordingTests {
    private let english = Locale(identifier: "en_US")

    @Test func buttonsSayExactlyWhatTheyDo() {
        #expect(Wording.move(14, 3_200_000_000, locale: english) == "Move 14 items (3.2 GB) to Trash")
        #expect(Wording.move(1, 1_500_000, locale: english) == "Move 1 item (1.5 MB) to Trash")
        #expect(Wording.move(2, of: "leftover", 1_500_000, locale: english) == "Move 2 leftovers (1.5 MB) to Trash")
        #expect(Wording.move(0, 0, locale: english) == "Move to Trash")
        #expect(Wording.uninstall("Compass", leftovers: 6, 1_200_000_000, locale: english) == "Move Compass and 6 leftovers (1.2 GB) to Trash")
        #expect(Wording.uninstall("Compass", leftovers: 1, 1_200_000_000, locale: english) == "Move Compass and 1 leftover (1.2 GB) to Trash")
        #expect(Wording.uninstall("Compass", leftovers: 0, 1_200_000_000, locale: english) == "Move Compass (1.2 GB) to Trash")
        #expect(Wording.memory(16 << 30, locale: english) == "16 GB" && Wording.size(16 << 30, locale: english) == "17.18 GB")
    }

    @Test func datesAreCountedInDaysOfTheCalendar() throws {
        let now = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 9)))
        func ago(_ days: Double) -> String { Wording.ago(now.addingTimeInterval(-days * .day), now: now) }
        #expect(ago(0.1) == "today")
        #expect(ago(0.5) == "yesterday")
        #expect(ago(5) == "5 days ago")
        #expect(ago(21) == "3 weeks ago")
        #expect(ago(120) == "4 months ago")
        #expect(ago(800) == "2 years ago")
        #expect(ago(-3) == "today")
    }

    @Test func pathsInTheHomeFolderAreShort() {
        let home = URL(fileURLWithPath: "/x/home")
        #expect(Wording.path(home.appendingPathComponent("Library/Caches"), home: home) == "~/Library/Caches")
        #expect(Wording.path(URL(fileURLWithPath: "/x/homework"), home: home) == "/x/homework")
    }
}
