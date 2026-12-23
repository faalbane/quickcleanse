import Foundation

/// An app nobody has: a name, an icon, and what it takes up.
struct DemoApp {
    let ref: AppRef
    let symbol: String
    let colors: (UInt32, UInt32)
    let version: String
    let megabytes: Int64
    let openedDaysAgo: Double
    /// Name, folder in Library, and megabytes.
    var leftovers: [(name: String, folder: String, megabytes: Int64)] = []
}

/// A Mac that does not exist, with about 38 GB to clean up. All of it is in a folder that no real Mac has.
enum DemoData {
    static let places = Places(
        home: URL(fileURLWithPath: "/Demo/Home"), applications: [URL(fileURLWithPath: "/Demo/Applications")],
        sharedLibrary: URL(fileURLWithPath: "/Demo/Library"), volumes: URL(fileURLWithPath: "/Demo/Volumes")
    )
    static let choices = Choices(
        keep: KeepList(apps: [app("Lantern").ref], folders: []),
        projectFolders: [places.home.appendingPathComponent("Projects")],
        largeFileFolders: ["Movies", "Downloads"].map(places.home.appendingPathComponent)
    )
    static let openApps = ["Compass", "Juniper", "Harbor", "Easel", "Tempo", "Skylark"].map { app($0).ref }

    // MARK: Apps

    static let apps = [
        make("Compass", "location.north.circle.fill", (0x4FA3F7, 0x1F5FC4), "128.0", 612, 0, [("App data", "Application Support", 1_840), ("Settings", "Preferences", 1), ("Web data", "WebKit", 212)]),
        make("Easel", "paintbrush.pointed.fill", (0xF2789F, 0xB83268), "2026.2", 2_140, 1, [("App data", "Application Support", 690), ("Shared data", "Group Containers", 88), ("Settings", "Preferences", 1)]),
        make("Harbor", "bubble.left.and.bubble.right.fill", (0x8E7BF5, 0x5140B8), "4.41", 412, 0, [("App data", "Application Support", 960), ("Open windows", "Saved Application State", 2)]),
        make("Juniper", "chevron.left.forwardslash.chevron.right", (0x3F4757, 0x1B202B), "1.96", 780, 0, [("App data", "Application Support", 1_120), ("Settings", "Preferences", 1)]),
        make("Lantern", "note.text", (0xF5C04A, 0xC78414), "7.3", 64, 2, [("App data", "Containers", 48)]),
        make("Meadow", "camera.macro", (0x72C865, 0x2F8A3A), "11.0.2", 1_310, 41, [("App data", "Containers", 236), ("Scripts", "Application Scripts", 1)]),
        make("Orbit", "person.2.fill", (0x3DB8C9, 0x14707F), "6.1", 356, 9, [("App data", "Application Support", 142), ("Background helper", "LaunchAgents", 1), ("Settings", "Preferences", 1)]),
        make("Pinwheel", "cube.fill", (0xF08A4B, 0xB84A17), "4.2", 4_830, 214, [
            ("App data", "Application Support", 1_460), ("Caches", "Caches", 318), ("Shared data", "Group Containers", 74), ("Logs", "Logs", 26), ("Settings", "Preferences", 1), ("Open windows", "Saved Application State", 1),
        ]),
        make("Quarry", "cylinder.split.1x2.fill", (0x7C8798, 0x434C5B), "15.4", 290, 96, [("App data", "Application Support", 520)]),
        make("Skylark", "envelope.fill", (0x5CB8F5, 0x2173B5), "3.8", 122, 0, [("App data", "Containers", 1_270), ("Settings", "Preferences", 1)]),
        make("Tempo", "music.note", (0xEF5B5B, 0xA82424), "12.9", 318, 0, [("App data", "Application Support", 145)]),
        make("Tidewater", "gamecontroller.fill", (0x4B79E4, 0x253B8F), "1.7", 11_240, 402, [("App data", "Application Support", 384), ("Settings", "Preferences", 1)]),
    ]

    static func app(_ name: String) -> DemoApp { apps.first { $0.ref.name == name }! }

    static func entries() -> [AppEntry] {
        apps.map { app in
            let url = places.applications[0].appendingPathComponent("\(app.ref.name).app")
            var finding = finding(url, .app, app.ref.name, app.megabytes, days: app.openedDaysAgo)
            finding.owners = [app.ref]
            let isKept = choices.keep.app(among: [app.ref]) != nil
            return AppEntry(app: InstalledApp(url: url, ref: app.ref, version: app.version), bytes: finding.bytes, lastOpened: finding.lastUsed,
                            finding: isKept ? nil : finding, refusal: isKept ? .kept(app.ref.name) : nil)
        }
    }

    static func leftovers(of ref: AppRef) -> [Finding] {
        app(ref.name).leftovers.map { name, folder, megabytes in
            let file = folder == "Preferences" || folder == "LaunchAgents" ? "\(ref.bundleID).plist" : ref.bundleID
            var finding = finding(places.inLibrary("\(folder)/\(file)"), .leftover, name, megabytes, days: 3)
            finding.owners = [ref]
            if name == "Shared data" {
                finding.isTicked = false
                finding.why = "May hold documents you want to keep."
            }
            return finding
        }
    }

    // MARK: Findings

    static func findings(_ scan: Scan) -> [Finding] {
        switch scan {
        case .junk: return caches + logs + crashReports + installers
        case .developer: return xcode + packages + modules
        case .largeFiles: return files
        }
    }

    private static let caches: [Finding] = [("Compass", 2_410), ("Tempo", 1_930), ("Harbor", 1_190), ("Easel", 834), ("Orbit", 512), ("Meadow", 388), ("Juniper", 291), ("Quarry", 58)].map { name, megabytes in
        let app = app(name)
        var cache = finding(places.inLibrary("Caches/\(app.ref.bundleID)"), .cache, name, Int64(megabytes), days: max(0.1, app.openedDaysAgo))
        cache.owners = [app.ref]
        cache.isInUse = openApps.contains(app.ref)
        cache.explain("\(name) makes these files again when it needs them.", now: Date(), restDays: 1)
        return cache
    } + [finding(places.inLibrary("Caches/com.example.sundial"), .cache, "com.example.sundial", 184, days: 320, why: "The app that made these files is not in your Applications folder.")]

    private static let logs = [("Harbor", 212, 0.2), ("Orbit", 64, 9), ("Pinwheel", 31, 214)].map { name, megabytes, days in
        var log = finding(places.inLibrary("Logs/\(name)"), .log, name, Int64(megabytes), days: days)
        log.owners = [app(name).ref]
        log.isInUse = openApps.contains(app(name).ref)
        log.explain("Only useful to find out what went wrong. New ones are made as needed.", now: Date(), restDays: 1)
        return log
    }

    private static let crashReports = [("Pinwheel", 214.0), ("Pinwheel", 230), ("Meadow", 43)].enumerated().map { index, report in
        finding(places.inLibrary("Logs/DiagnosticReports/\(report.0)-\(index).ips"), .crashReport, report.0, 1, days: report.1, why: "macOS wrote this when \(report.0) had a problem. Nothing needs it.")
    }

    private static let installers = [("Pinwheel 4.2.dmg", 940, 218.0), ("Orbit Installer.pkg", 172, 95)].map { name, megabytes, days in
        finding(places.home.appendingPathComponent("Downloads/\(name)"), .installer, name, Int64(megabytes), days: days, isTicked: false, why: "You only need it to install the app again.")
    }

    private static let xcode = [
        finding(places.inLibrary("Developer/Xcode/DerivedData/Skyline"), .derivedData, "Skyline", 2_920, days: 34, why: "Xcode makes this again the next time you build."),
        finding(places.inLibrary("Developer/Xcode/DerivedData/Fieldnotes"), .derivedData, "Fieldnotes", 1_710, days: 2, isTicked: false, why: "Used in the last 7 days, so it is not ticked."),
        finding(places.inLibrary("Developer/Xcode/DerivedData/ModuleCache.noindex"), .derivedData, "ModuleCache (all projects)", 906, days: 12, why: "Xcode makes this again the next time you build."),
        finding(places.inLibrary("Developer/Xcode/Archives/Skyline.xcarchive"), .archive, "Skyline 1.4", 382, days: 260, isTicked: false, why: "Keep it if you shipped this version: it makes crash reports readable."),
        finding(places.inLibrary("Developer/Xcode/iOS DeviceSupport/18.6"), .deviceSupport, "iOS 18.6 (22G86)", 1_740, days: 120, why: "Xcode copies this again when you connect a device with this version."),
        finding(places.inLibrary("Developer/Xcode/iOS DeviceSupport/26.2"), .deviceSupport, "iOS 26.2 (23C55)", 1_620, days: 11, isTicked: false, why: "Your newest iOS version, so it is not ticked."),
        finding(places.inLibrary("Developer/CoreSimulator/Devices/1"), .simulator, "iPhone 14", 948, days: 300, why: "The system version it needs is no longer installed, so it cannot start."),
    ]

    private static let packages = [("Homebrew downloads", "Library/Caches/Homebrew", 716, 6.0), ("npm", ".npm/_cacache", 604, 21), ("Swift packages", "Library/Caches/org.swift.swiftpm", 438, 34), ("pip", "Library/Caches/pip", 187, 77)].map { name, path, megabytes, days in
        finding(places.home.appendingPathComponent(path), .toolCache, name, Int64(megabytes), days: days, why: "Fetched or built again when a project needs it.")
    }

    private static let modules = [("storefront", 522, 130.0), ("fieldnotes-web", 381, 88), ("blog/theme", 214, 410)].map { name, megabytes, days in
        finding(places.home.appendingPathComponent("Projects/\(name)/node_modules"), .nodeModules, name, Int64(megabytes), days: days, why: "Your package manager fetches these again when you go back to the project.")
    }

    private static let files = [
        ("Movies/Island trip.mov", 6_840, 512.0), ("Movies/Product demo, take 3.mov", 3_910, 96), ("Movies/Interview, uncut.mov", 2_580, 204),
        ("Downloads/Windmill scans.zip", 1_370, 61), ("Downloads/Lecture 12.mp4", 742, 33), ("Movies/Field recordings.wav", 364, 18),
    ].map { path, megabytes, days in
        let url = places.home.appendingPathComponent(path)
        return finding(url, .largeFile, url.lastPathComponent, Int64(megabytes), days: days, isTicked: false)
    }

    static func finding(_ url: URL, _ category: Category, _ name: String, _ megabytes: Int64, days: Double, isTicked: Bool = true, why: String = "") -> Finding {
        Finding(url: url, category: category, name: name, why: why, bytes: megabytes * 1_000_000 - 40_000, lastUsed: Date(timeIntervalSinceNow: -days * .day),
                isTicked: isTicked, identity: FileIdentity(stat()))
    }

    // MARK: Startup, memory and health

    static func startupItems() -> [StartupItem] {
        func item(_ place: StartupItem.Place, _ label: String, _ name: String, owner: String?, isMissing: Bool = false, isOn: Bool = true) -> StartupItem {
            let folder = place == .person ? places.inLibrary("LaunchAgents") : places.sharedLibrary.appendingPathComponent(place == .everyone ? "LaunchAgents" : "LaunchDaemons")
            let url = folder.appendingPathComponent("\(label).plist")
            return StartupItem(
                url: url, place: place, label: label, name: name, program: "/Demo/Applications/\(name).app", isProgramMissing: isMissing, isOn: isOn,
                owners: owner.map { [app($0).ref] } ?? [], canSwitch: place == .person, finding: place == .person ? finding(url, .launchAgent, name, 1, days: 90) : nil
            )
        }
        return [
            item(.person, "com.example.easel.updater", "Easel", owner: "Easel", isOn: false),
            item(.person, "com.example.harbor.helper", "Harbor", owner: "Harbor"),
            item(.person, "com.example.sundial.agent", "Sundial", owner: nil, isMissing: true),
            item(.person, "com.example.tempo.launcher", "Tempo", owner: "Tempo"),
            item(.everyone, "com.example.orbit.updater", "Orbit", owner: "Orbit"),
            item(.service, "com.example.pinwheel.license", "Pinwheel", owner: "Pinwheel"),
            item(.service, "com.example.quarry.server", "Quarry", owner: "Quarry"),
        ]
    }

    static func memory() -> [AppMemory] {
        [("Compass", 3_420, 14), ("Juniper", 2_180, 9), ("Harbor", 1_240, 6), ("Easel", 986, 4), ("Tempo", 548, 3), ("Skylark", 312, 1)]
            .map { name, megabytes, processes in AppMemory(name: name, app: app(name).ref, bytes: Int64(megabytes) << 20, processes: processes) }
    }

    static let health = Health(
        disk: DiskUse(name: "Macintosh HD", total: 994_660_000_000, available: 212_400_000_000),
        memory: MemoryUse(total: 24 << 30, used: 16_900 << 20, swap: 0, pressure: .normal)
    )

    private static func make(_ name: String, _ symbol: String, _ colors: (UInt32, UInt32), _ version: String, _ megabytes: Int64, _ days: Double, _ leftovers: [(String, String, Int64)]) -> DemoApp {
        DemoApp(ref: AppRef(bundleID: "com.example.\(name.lowercased())", name: name), symbol: symbol, colors: colors, version: version, megabytes: megabytes, openedDaysAgo: days, leftovers: leftovers)
    }
}
