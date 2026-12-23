import Foundation
import Testing
@testable import QuickCleanse

@Suite struct SafetyRulesTests {
    let mac: MadeUpMac

    init() throws { mac = try MadeUpMac() }

    // MARK: Where things may be

    @Test func allowsWhatEachScanFinds() throws {
        let projects = try mac.folder("Code"), films = try mac.folder("Movies")
        let choices = Choices(projectFolders: [projects], largeFileFolders: [films])
        let device = "0F1E2D3C-0000-4000-8000-ABCDEF012345"
        let allowed: [(String, QuickCleanse.Category)] = [
            ("Library/Caches/com.example.compass/data", .cache),
            ("Library/Logs/Compass/today.log", .log),
            ("Library/Developer/Xcode/DerivedData/Compass-abc/Build/x", .derivedData),
            ("Library/Developer/Xcode/iOS DeviceSupport/18.1 (22B83)/x", .deviceSupport),
            ("Library/Developer/CoreSimulator/Devices/\(device)/device.plist", .simulator),
            ("Library/Application Support/com.example.compass/x", .leftover),
            ("Library/Containers/com.example.compass/x", .leftover),
            ("Library/Group Containers/ABCDE12345.shared/x", .leftover),
        ]
        for (path, category) in allowed {
            let item = try mac.file(path).deletingLastPathComponent()
            let top = category == .derivedData ? item.deletingLastPathComponent() : item
            try mac.rules(choices).check(mac.finding(top, category, owners: [.compass]))
        }
        let files: [(String, QuickCleanse.Category)] = [
            ("Library/Logs/DiagnosticReports/Compass-2026-01-02-030405.ips", .crashReport),
            ("Library/Logs/DiagnosticReports/Retired/Compass-2026-01-02-030405.ips", .crashReport),
            ("Downloads/Compass 4.dmg", .installer),
            ("Downloads/Compass 4.PKG", .installer),
            ("Library/Preferences/com.example.compass.plist", .leftover),
            ("Library/Preferences/ByHost/com.example.compass.0F1E.plist", .leftover),
            ("Library/LaunchAgents/com.example.agent.plist", .launchAgent),
            ("Movies/holiday/film.mov", .largeFile),
        ]
        for (path, category) in files { try mac.rules(choices).check(mac.finding(mac.file(path), category, owners: [.compass])) }
        for path in [".npm/_cacache", "Library/Caches/Homebrew", ".gradle/caches"] {
            try mac.rules(choices).check(mac.finding(mac.folder(path), .toolCache))
        }
        try mac.rules(choices).check(mac.finding(mac.folder("Code/site/node_modules"), .nodeModules))
        try mac.rules(choices).check(mac.finding(mac.folder("Library/Developer/Xcode/Archives/2025-01-02/Compass.xcarchive"), .archive))
        for folder in mac.places.applications {
            try mac.rules(choices).check(mac.finding(mac.app("Compass", id: "com.example.compass", in: folder), .app))
        }
        let suite = mac.places.applications[0].appendingPathComponent("Example Suite 2026")
        try mac.rules(choices).check(mac.finding(mac.app("Easel", id: "com.example.easel", in: suite), .app))
    }

    @Test(arguments: QuickCleanse.Category.allCases)
    func neverTheFolderThatIsCleaned(_ category: QuickCleanse.Category) throws {
        let code = try mac.folder("Code"), films = try mac.folder("Movies")
        let rules = mac.rules(Choices(projectFolders: [code], largeFileFolders: [films]))
        let folders = [
            "Library/Caches", "Library/Logs", "Library/Logs/DiagnosticReports", "Downloads", "Applications", "Library",
            "Library/Application Support", "Library/Preferences", "Library/LaunchAgents", "Library/Containers", ".npm", ".cargo",
            "Library/Developer/Xcode/DerivedData", "Library/Developer/Xcode/Archives", "Library/Developer/CoreSimulator/Devices",
            "Code", "Movies",
        ]
        for path in folders {
            let folder = try mac.folder(path)
            #expect(throws: Refusal.self, "\(category) allowed \(path)") { try rules.check(mac.finding(folder, category)) }
        }
        #expect(throws: Refusal.self) { try rules.check(mac.finding(mac.root.appendingPathComponent("disk/home"), category)) }
        #expect(throws: Refusal.self) { try rules.check(mac.finding(mac.places.applications[0], category)) }
    }

    @Test(arguments: QuickCleanse.Category.allCases)
    func neverTheTemporaryFolderOrAnythingElse(_ category: QuickCleanse.Category) throws {
        let rules = mac.rules()
        let elsewhere = mac.root.appendingPathComponent("T/com.example.compass")
        try mac.write(elsewhere.appendingPathComponent("lock"), Data(count: 10), daysOld: 90)
        #expect(throws: Refusal.outside) { try rules.check(mac.finding(elsewhere, category)) }
        for path in [".ssh/id_ed25519", "notes.txt", "Library/Application Support/notes.txt/x", "Library/Other/thing"] {
            #expect(throws: Refusal.outside, "\(category) allowed \(path)") { try rules.check(mac.finding(mac.file(path), category)) }
        }
    }

    @Test func aPathThatClimbsOutIsRefused() throws {
        try mac.file("Documents/letter.txt")
        try mac.folder("Library/Caches/com.example.compass")
        for path in ["Library/Caches/com.example.compass/../../../Documents", "Library/Caches/../Caches/com.example.compass/..", "Library/Caches/."] {
            let url = URL(fileURLWithPath: mac.home.path + "/" + path)
            #expect(throws: (any Error).self, "allowed \(path)") { try mac.rules().check(mac.finding(url, .cache)) }
        }
    }

    /// Every one of these is a single step away from something that may go.
    @Test func eachCategoryKeepsToItsOwnShape() throws {
        let rules = mac.rules(Choices(projectFolders: [try mac.folder("Code")]))
        let files: [(String, QuickCleanse.Category)] = [
            ("Library/Caches/notes.db", .cache),
            ("Library/Logs/Compass/deep.log", .log),
            ("Library/Logs/DiagnosticReports/Retired/old/Compass.ips", .crashReport),
            ("Downloads/taxes.pdf", .installer),
            ("Downloads/old/Compass.dmg", .installer),
            ("Library/LaunchAgents/com.example.compass.txt", .launchAgent),
            ("Library/LaunchAgents/com.example.compass.txt", .leftover),
            ("Library/Developer/Xcode/DerivedData/info.plist", .derivedData),
            ("Library/Developer/Xcode/Archives/2025-01-02/Compass.xcarchive", .archive),
            ("Library/Developer/Xcode/iOS DeviceSupport/18.1", .deviceSupport),
            ("Library/Developer/CoreSimulator/Devices/0F1E2D3C-0000-4000-8000-ABCDEF012345", .simulator),
            (".npm/_cacache", .toolCache),
            ("Code/site/node_modules", .nodeModules),
            ("Applications/Compass.app", .app),
        ]
        let folders: [(String, QuickCleanse.Category)] = [
            ("Library/Caches/com.example.compass/deep", .cache),
            ("Library/Logs/DiagnosticReports/Compass.ips", .crashReport),
            ("Downloads/Compass.pkg", .installer),
            ("Library/LaunchAgents/com.example.compass.plist", .launchAgent),
            ("Library/LaunchAgents/com.example.compass.plist", .leftover),
            ("Library/Application Support/Compass/com.example.compass", .leftover),
            ("Library/Developer/Xcode/Archives/2025-01-02/Notes", .archive),
            ("Library/Developer/Xcode/Archives/Compass.xcarchive", .archive),
            ("Library/Developer/CoreSimulator/Devices/Notes", .simulator),
            (".npm/other", .toolCache),
            (".cargo/bin", .toolCache),
            ("Code/site/modules", .nodeModules),
            ("Applications/Compass", .app),
            ("Applications/one/two/three/Compass.app", .app),
        ]
        let wrong = try files.map { (try mac.file($0), $1) } + folders.map { (try mac.folder($0), $1) }
        for (url, category) in wrong {
            #expect(throws: Refusal.outside, "\(category) allowed \(url.path)") { try rules.check(mac.finding(url, category, owners: [.compass])) }
        }
        let inside = try mac.app("Helper", id: "com.example.helper", in: mac.app("Compass", id: "com.example.compass").appendingPathComponent("Contents"))
        #expect(throws: Refusal.outside) { try rules.check(mac.finding(inside, .app)) }
    }

    @Test func aCacheWithSomethingPreciousInItNeverGoesWhole() throws {
        for (path, category) in [("Library/Caches/com.example.compass", QuickCleanse.Category.cache), ("Library/Caches/com.example.compass", .leftover), ("Library/Caches/Homebrew", .toolCache)] {
            for name in ["LocalHistory", "a/virtualenvs", "a/b/localhistory"] {
                try mac.file("\(path)/\(name)/x")
                let folder = try mac.finding(mac.at(path), category, owners: [.compass])
                #expect(throws: Refusal.holds(URL(fileURLWithPath: name).lastPathComponent)) { try mac.rules().check(folder) }
                try FileManager.default.removeItem(at: mac.at(path))
            }
        }
    }

    @Test func aSearchThatWasCutShortProvesNothing() async throws {
        let cache = try mac.finding(mac.file("Library/Caches/com.example.compass/x").deletingLastPathComponent(), .cache)
        let rules = mac.rules()
        await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(throws: Refusal.stopped) { try rules.check(cache) }
        }.value
    }

    @Test func onlyWhatLiesBesideSomethingPreciousGoesOneByOne() throws {
        for path in ["JetBrains/Editor/LocalHistory/x", "JetBrains/Editor/index/deep/x", "JetBrains/other/deep/x", "com.apple.x/LocalHistory/x", "com.apple.x/index/x"] {
            try mac.file("Library/Caches/\(path)")
        }
        func check(_ path: String, _ choices: Choices = Choices()) throws { try mac.rules(choices).check(mac.finding(mac.at("Library/Caches/\(path)"), .cache)) }
        try check("JetBrains/Editor/index")
        try check("JetBrains/other")
        for path in ["JetBrains/Editor/index/deep", "JetBrains/other/deep"] { #expect(throws: Refusal.outside) { try check(path) } }
        for path in ["JetBrains", "JetBrains/Editor", "JetBrains/Editor/LocalHistory"] { #expect(throws: Refusal.holds("LocalHistory")) { try check(path) } }
        // The folders around it say whose it is.
        #expect(throws: Refusal.apple) { try check("com.apple.x/index") }
        let editor = AppRef(bundleID: "com.jetbrains.editor", name: "Editor")
        #expect(throws: Refusal.kept("Editor")) { try check("JetBrains/other", Choices(keep: KeepList(apps: [editor]))) }
    }

    @Test func modulesInsideAnAppAreAPartOfIt() throws {
        let choices = Choices(projectFolders: [mac.home, mac.at("Downloads/Compass.app/Contents")])
        for folder in ["Applications/Compass.app/Contents/Resources/app", "Downloads/Compass.app/Contents/app"] {
            #expect(throws: Refusal.outside) { try mac.rules(choices).check(mac.finding(mac.folder("\(folder)/node_modules"), .nodeModules)) }
        }
    }

    @Test func aChosenFolderHasToBeAPlaceForThatKind() throws {
        let elsewhere = mac.root.appendingPathComponent("Elsewhere")
        let choices = Choices(projectFolders: [elsewhere, mac.at("Library/Tools"), mac.at("Code")], largeFileFolders: [elsewhere])
        let module = elsewhere.appendingPathComponent("site/node_modules/react.js"), film = elsewhere.appendingPathComponent("film.mov")
        for file in [module, film] { try mac.write(file, Data(count: 10), daysOld: 90) }
        let wrong: [(URL, QuickCleanse.Category)] = [
            (module.deletingLastPathComponent(), .nodeModules),
            (try mac.folder("Library/Tools/site/node_modules"), .nodeModules),
            (try mac.folder("Code/site/node_modules/react/node_modules"), .nodeModules),
            (try mac.folder("Code/.old/site/node_modules"), .nodeModules),
            (film, .largeFile),
        ]
        for (url, category) in wrong {
            #expect(throws: Refusal.outside, "allowed \(url.path)") { try mac.rules(choices).check(mac.finding(url, category)) }
        }
    }

    @Test func aLeftoverCarriesTheNameOfItsApp() throws {
        for path in ["Library/Application Support/Compass Backup", "Library/Preferences/com.example.compassion.plist"] {
            #expect(throws: Refusal.outside) { try mac.rules().check(mac.finding(mac.file(path), .leftover, owners: [.compass])) }
        }
        #expect(throws: Refusal.outside) { try mac.rules().check(mac.finding(mac.file("Library/Preferences/com.example.compass.plist"), .leftover)) }
    }

    // MARK: Symbolic links

    @Test func aLinkIsLeftAloneWhereverItPoints() throws {
        let letters = try mac.folder("Documents/letters")
        for target in [letters, try mac.folder("Library/Caches/real"), mac.at("nowhere")] {
            let link = try mac.link("Library/Caches/com.example.\(UUID().uuidString)", to: target)
            #expect(throws: Refusal.link) { try mac.rules().check(mac.finding(link, .cache)) }
        }
    }

    @Test func aCacheFolderThatIsALinkIsNotFollowed() throws {
        try mac.file("Documents/com.example.compass/thesis.txt")
        let caches = try mac.link("Library/Caches", to: mac.at("Documents"))
        let throughLink = caches.appendingPathComponent("com.example.compass")
        #expect(throws: Refusal.outside) { try mac.rules().check(mac.finding(throughLink, .cache)) }
    }

    @Test func aLinkHigherUpIsNoticedToo() throws {
        let elsewhere = mac.root.appendingPathComponent("elsewhere")
        try mac.write(elsewhere.appendingPathComponent("DerivedData/Compass-abc/x"), Data(count: 10), daysOld: 90)
        try mac.link("Library/Developer/Xcode", to: elsewhere)
        let build = mac.at("Library/Developer/Xcode/DerivedData/Compass-abc")
        #expect(throws: Refusal.outside) { try mac.rules().check(mac.finding(build, .derivedData)) }
    }

    @Test func aChosenFolderThatBecameALinkIsNotFollowed() throws {
        try mac.file("Documents/site/node_modules/x")
        let code = try mac.link("Code", to: mac.at("Documents"))
        let rules = mac.rules(Choices(projectFolders: [code]))
        #expect(throws: Refusal.self) { try rules.check(mac.finding(code.appendingPathComponent("site/node_modules"), .nodeModules)) }
    }

    // MARK: Swapped files

    @Test func whatTookTheItemsPlaceIsLeftAlone() throws {
        let cache = try mac.file("Library/Caches/com.example.compass/data").deletingLastPathComponent()
        let finding = try mac.finding(cache, .cache)
        try mac.rules().check(finding)

        try FileManager.default.moveItem(at: cache, to: mac.at("aside"))
        #expect(throws: Refusal.gone) { try mac.rules().check(finding) }
        try mac.file("Library/Caches/com.example.compass/data")
        #expect(throws: Refusal.replaced) { try mac.rules().check(finding) }
        try FileManager.default.removeItem(at: cache)
        try mac.link("Library/Caches/com.example.compass", to: mac.at("aside"))
        #expect(throws: Refusal.link) { try mac.rules().check(finding) }
    }

    // MARK: The person's own folders

    @Test(arguments: ["Documents", "Desktop", "Pictures", "Music", "Movies"])
    func personalFoldersOnlyGiveUpLargeFiles(_ name: String) throws {
        let folder = try mac.folder(name)
        let choices = Choices(projectFolders: [folder, mac.home], largeFileFolders: [folder])
        let modules = try mac.folder("\(name)/site/node_modules")
        #expect(throws: Refusal.personal(name)) { try mac.rules(choices).check(mac.finding(modules, .nodeModules)) }
        try mac.rules(choices).check(mac.finding(mac.file("\(name)/film.mov"), .largeFile))
    }

    @Test(arguments: ["Mail", "Messages", "Keychains", "Application Support", "Caches"])
    func largeFilesNeverComeOutOfLibrary(_ name: String) throws {
        let file = try mac.file("Library/\(name)/big.db")
        for folder in [mac.home, mac.places.library, mac.places.inLibrary(name)] {
            #expect(throws: Refusal.self) { try mac.rules(Choices(largeFileFolders: [folder])).check(mac.finding(file, .largeFile)) }
        }
    }

    @Test func largeFilesMayComeOutOfChosenCloudFolders() throws {
        for path in ["Library/Mobile Documents/com~apple~CloudDocs", "Library/CloudStorage/Example"] {
            let folder = try mac.folder(path), file = try mac.file("\(path)/film.mov")
            try mac.rules(Choices(largeFileFolders: [folder])).check(mac.finding(file, .largeFile))
            #expect(throws: Refusal.outside) { try mac.rules(Choices(largeFileFolders: [mac.home])).check(mac.finding(file, .largeFile)) }
        }
    }

    @Test(arguments: [".git/objects/pack/pack-1.pack", "site/.git/lfs/x", "Photos Library.photoslibrary/originals/1.heic", "Compass.app/Contents/x", "Film.fcpbundle/media.mov"])
    func partsOfSomethingBiggerAreNotLargeFiles(_ path: String) throws {
        let folder = try mac.folder("Pictures")
        let file = try mac.file("Pictures/\(path)")
        #expect(throws: Refusal.outside) { try mac.rules(Choices(largeFileFolders: [folder])).check(mac.finding(file, .largeFile)) }
    }

    @Test func librariesOfMediaAndBackupsAreNeverLargeFiles() throws {
        let folder = try mac.folder("Pictures")
        for name in ["Photos Library.photoslibrary", "Music Library.musiclibrary", "TV Library.tvlibrary", "Compass.backupbundle", "Backups.backupdb"] {
            let library = try mac.folder("Pictures/\(name)")
            #expect(throws: Refusal.outside) { try mac.rules(Choices(largeFileFolders: [folder])).check(mac.finding(library, .largeFile)) }
        }
        #expect(throws: Refusal.outside) { try mac.rules(Choices(largeFileFolders: [folder])).check(mac.finding(mac.folder("Pictures/Holiday"), .largeFile)) }
    }

    // MARK: Other disks

    @Test func otherDisksOnlyGiveUpLargeFiles() throws {
        let cache = try mac.finding(mac.folder("Library/Caches/com.example.compass"), .cache)
        let facts = try FileFacts(at: cache.url)
        let mounted = FileFacts(identity: facts.identity, disk: facts.disk + 1, realPath: facts.realPath, isLocked: false)
        #expect(throws: Refusal.otherDisk) { try mac.rules().check(cache, mounted) }
        try mac.rules().check(cache, facts)
    }

    // MARK: The keep list

    @Test func aKeptFolderIsSafeFromEverySide() throws {
        let cache = try mac.file("Library/Caches/com.example.compass/maps/europe.map").deletingLastPathComponent().deletingLastPathComponent()
        let finding = try mac.finding(cache, .cache)
        for path in ["Library/Caches/com.example.compass", "Library/Caches", "Library/Caches/com.example.compass/maps", "library/CACHES/Com.Example.Compass", "Library"] {
            var choices = Choices()
            choices.keep.folders = [mac.at(path)]
            #expect(throws: Refusal.kept(mac.at(path).lastPathComponent), "touched \(path)") { try mac.rules(choices).check(finding) }
        }
        var choices = Choices()
        choices.keep.folders = [mac.at("Library/Caches/com.example"), mac.at("Library/Caches/com.example.compass2")]
        try mac.rules(choices).check(finding)
    }

    @Test func aKeptFolderGivenThroughALinkIsSafeToo() throws {
        let cache = try mac.folder("Library/Caches/com.example.compass")
        var choices = Choices()
        choices.keep.folders = [try mac.link("shortcut", to: cache)]
        #expect(throws: Refusal.kept("shortcut")) { try mac.rules(choices).check(mac.finding(cache, .cache)) }
    }

    @Test func aKeptAppKeepsEverythingItOwns() throws {
        var choices = Choices()
        choices.keep.apps = [AppRef(bundleID: "COM.example.Compass", name: "Compass")]
        let cache = try mac.finding(mac.folder("Library/Caches/com.example.compass"), .cache, owners: [.compass])
        let app = try mac.finding(mac.app("Compass", id: "com.example.compass"), .app, owners: [.compass])
        for finding in [cache, app] { #expect(throws: Refusal.kept("Compass")) { try mac.rules(choices).check(finding) } }
    }

    @Test func filesOfAKeptAppAreRecognisedByTheirName() throws {
        var choices = Choices()
        choices.keep.apps = [.compass]
        // The scan did not know whose they are, because the app is not in the Applications folder.
        for (path, category) in [
            ("Library/Caches/com.example.compass/x", QuickCleanse.Category.cache), ("Library/Logs/Compass/x", .log),
            ("Library/LaunchAgents/com.example.compass.helper.plist", .launchAgent),
        ] {
            let file = try mac.file(path)
            let finding = try mac.finding(category == .launchAgent ? file : file.deletingLastPathComponent(), category)
            #expect(throws: Refusal.kept("Compass")) { try mac.rules(choices).check(finding) }
            try mac.rules().check(finding)
        }
    }

    // MARK: Open apps, macOS and QuickCleanse

    @Test func anAppIsNotRemovedWhileItIsOpen() throws {
        for (url, category) in [
            (try mac.app("Compass", id: "com.example.compass"), QuickCleanse.Category.app),
            (try mac.folder("Library/Application Support/com.example.compass"), .leftover),
        ] {
            let finding = try mac.finding(url, category, owners: [.compass], isInUse: true)
            #expect(throws: Refusal.open("Compass")) { try mac.rules(open: [.compass]).check(finding) }
            try mac.rules().check(finding)
        }
    }

    @Test func xcodeKeepsItsFilesWhileItIsOpen() throws {
        let build = try mac.finding(mac.folder("Library/Developer/Xcode/DerivedData/Compass-abc"), .derivedData, owners: [.xcode], isInUse: true)
        #expect(throws: Refusal.open("Xcode")) { try mac.rules(open: [.xcode]).check(build) }
        try mac.rules().check(build)
    }

    /// Otherwise a scan would offer something that is refused as soon as the app has quit.
    @Test func beingOpenIsTheLastReasonToRefuse() throws {
        let build = try mac.folder("Library/Developer/Xcode/DerivedData/Compass-abc")
        let choices = Choices(keep: KeepList(folders: [build]))
        #expect(throws: Refusal.kept("Compass-abc")) { try mac.rules(choices, open: [.xcode]).check(mac.finding(build, .derivedData, owners: [.xcode])) }
    }

    @Test func aCacheMayGoWhileItsAppIsOpenOnlyIfThePersonSawThat() throws {
        let cache = try mac.folder("Library/Caches/com.example.compass")
        let seen = try mac.finding(cache, .cache, owners: [.compass], isInUse: true)
        let unseen = try mac.finding(cache, .cache, owners: [.compass])
        try mac.rules(open: [.compass]).check(seen)
        #expect(throws: Refusal.open("Compass")) { try mac.rules(open: [.compass]).check(unseen) }
    }

    @Test func whatBelongsToMacOSStays() throws {
        for (path, category) in [
            ("Library/Caches/com.apple.Safari", QuickCleanse.Category.cache), ("Library/Caches/COM.APPLE.bird", .cache),
            ("Library/Logs/com.apple.something", .log), ("Library/Preferences/com.apple.finder.plist", .leftover),
            ("Library/LaunchAgents/com.apple.agent.plist", .launchAgent), ("Library/Group Containers/group.com.apple.notes", .leftover),
        ] {
            #expect(throws: Refusal.apple) { try mac.rules().check(mac.finding(mac.file(path), category)) }
        }
        let pages = AppRef(bundleID: "com.apple.iWork.Pages", name: "Pages")
        #expect(throws: Refusal.apple) { try mac.rules().check(mac.finding(mac.app("Pages", id: pages.bundleID), .app, owners: [pages])) }
    }

    @Test func quickCleanseDoesNotRemoveItself() throws {
        let itself = AppRef(bundleID: "co.nextuptechnologies.QuickCleanse", name: "QuickCleanse")
        #expect(throws: Refusal.itself) { try mac.rules().check(mac.finding(mac.app("QuickCleanse", id: itself.bundleID), .app, owners: [itself])) }
    }

    @Test func aLockedItemStays() throws {
        let film = try mac.file("Movies/film.mov")
        #expect(chflags(film.path, UInt32(UF_IMMUTABLE)) == 0)
        defer { chflags(film.path, 0) }
        #expect(throws: Refusal.locked) { try mac.rules(Choices(largeFileFolders: [mac.at("Movies")])).check(mac.finding(film, .largeFile)) }
    }
}
