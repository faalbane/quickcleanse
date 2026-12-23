import Foundation

/// Finds what an app left in the Library folder.
struct LeftoverFinder {
    let places: Places
    let rules: SafetyRules
    /// Every installed app, because some files belong to more than one.
    let apps: [InstalledApp]
    /// The shared folders an app is allowed to use, from its signature.
    let groupsOfApp: @Sendable (URL) -> [String]
    /// Where the app with an ID is, also outside the Applications folders.
    let appWithID: @Sendable (String) -> URL?

    func leftovers(of app: InstalledApp) -> [Finding] {
        let others = apps.filter { $0.url != app.url }
        guard !others.contains(where: { $0.ref.isSame(as: app.ref) }) else { return [] }
        let appraiser = Appraiser(rules: rules)
        // Open apps count wherever they are: one that runs from another folder needs its files now.
        let open = appraiser.openApps.filter { !isPart(appWithID($0.bundleID), of: app) }
        let index = OwnerIndex(apps: [app.ref] + others.map(\.ref) + open)
        return (namedAfter(app, index) + groups(of: app, others, open) + agents(of: app, index)).compactMap { url, name in
            var finding = appraiser.finding(at: url, .leftover, name: name, owners: [app.ref])
            if name == Self.shared {
                finding?.isTicked = false
                finding?.why = "May hold documents you want to keep."
            } else if Self.holdsDocuments(url) {
                finding?.isTicked = false
                finding?.why = "Holds documents you may want to keep."
            }
            return finding
        }
    }

    /// Whether a container has anything in the folder macOS gives an app for documents, such as notes or
    /// virtual machines.
    static func holdsDocuments(_ url: URL) -> Bool {
        guard url.deletingLastPathComponent().lastPathComponent == "Containers" else { return false }
        var found = false
        _ = FileWalk(url.appendingPathComponent("Data/Documents")) { item in
            guard item.kind == .file, !item.isNamed(".DS_Store"), !item.isNamed(".localized") else { return .goOn }
            found = true
            return .stop
        }
        return found
    }

    private typealias Candidate = (url: URL, name: String)

    private func namedAfter(_ app: InstalledApp, _ index: OwnerIndex) -> [Candidate] {
        Territory.leftoverFolders.flatMap { folder in
            Folder.contents(of: places.inLibrary(folder)) { _ in }
                .filter { isNamed($0.lastPathComponent, after: app, index) }
                .map { ($0, Self.titles[folder] ?? folder) }
        }
    }

    private func groups(of app: InstalledApp, _ others: [InstalledApp], _ open: [AppRef]) -> [Candidate] {
        let mine = groupsOfApp(app.url).filter { !$0.isEmpty && !$0.contains("/") }
        guard !mine.isEmpty else { return [] }
        let elsewhere = open.filter { !BundleID.isApple($0.bundleID) && !app.ref.isSame(as: $0) }.compactMap { appWithID($0.bundleID) }
        let theirs = Set((others.map(\.url) + elsewhere).flatMap(groupsOfApp))
        return mine.filter { !theirs.contains($0) }.map { (places.inLibrary("Group Containers").appendingPathComponent($0), Self.shared) }
    }

    private func agents(of app: InstalledApp, _ index: OwnerIndex) -> [Candidate] {
        Folder.contents(of: places.inLibrary("LaunchAgents")) { _ in }
            .filter { url in
                let program = StartupFile(at: url)?.program
                return isNamed(url.lastPathComponent, after: app, index) || program.map { Paths.depth(of: $0, below: app.url.path) != nil } == true
            }
            .map { ($0, "Background helper") }
    }

    /// An app inside this one, such as its helper.
    private func isPart(_ other: URL?, of app: InstalledApp) -> Bool {
        other.map { Paths.depth(of: $0.path, below: app.url.path) != nil } ?? false
    }

    /// "com.example.app.beta" can be a file of com.example.app, or another app that is in none of the
    /// Applications folders.
    private func isNamed(_ item: String, after app: InstalledApp, _ index: OwnerIndex) -> Bool {
        guard index.owner(byIDOf: item).map(app.ref.isSame) == true else { return false }
        let rest = item.dropFirst(app.ref.bundleID.count + 1).split(separator: ".")
        return !rest.indices.contains { last in
            let id = ([app.ref.bundleID] + rest[...last].map(String.init)).joined(separator: ".")
            return appWithID(id).map { !isPart($0, of: app) } ?? false
        }
    }

    private static let shared = "Shared data"
    private static let titles = [
        "Application Support": "App data", "Application Scripts": "Scripts", "Containers": "App data", "HTTPStorages": "Web data", "WebKit": "Web data",
        "Preferences": "Settings", "Preferences/ByHost": "Settings for this Mac", "Saved Application State": "Open windows",
    ]
}
