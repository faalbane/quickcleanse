import Foundation

/// Where each kind of thing lives and what it looks like. Whatever does not fit is never removed.
struct Territory {
    /// Library folders in which macOS names things after the app they belong to.
    static let leftoverFolders = [
        "Application Support", "Application Scripts", "Caches", "Containers", "Cookies", "HTTPStorages", "Logs",
        "Preferences", "Preferences/ByHost", "Saved Application State", "WebKit",
    ]
    static let deviceSupportFolders = ["iOS", "iPadOS", "watchOS", "tvOS", "visionOS"].map { "Developer/Xcode/\($0) DeviceSupport" }

    private static let cloudFolders = ["Mobile Documents", "CloudStorage"]

    let places: Places
    let choices: Choices
    /// The home folder with links followed. Nothing below it is: a cache folder that is really elsewhere
    /// is not a cache folder.
    let home: String

    init?(places: Places, choices: Choices) {
        guard let home = Paths.resolved(places.home.path) else { return nil }
        self.places = places
        self.choices = choices
        self.home = home
    }

    /// The folder that allows this item to be cleaned, or nil when none does.
    func root(for finding: Finding, at facts: FileFacts) -> String? {
        let path = facts.realPath
        let name = URL(fileURLWithPath: path).lastPathComponent
        let kind = facts.identity.kind
        let isFile = kind == .file, isFolder = kind == .folder

        func library(_ folders: [String], levels: ClosedRange<Int> = 1...1) -> String? {
            folders.map { "\(home)/Library/\($0)" }.first { Paths.depth(of: path, below: $0).map(levels.contains) == true }
        }

        switch finding.category {
        case .cache:
            guard isFolder, let caches = library(["Caches"], levels: 1...Precious.deepestItem) else { return nil }
            // Deeper only when the folder around it cannot go whole.
            let isWhole = Paths.depth(of: path, below: caches) == 1
            return isWhole || Precious.name(in: URL(fileURLWithPath: path).deletingLastPathComponent()) != nil ? caches : nil
        case .log:
            return name != "DiagnosticReports" ? library(["Logs"]) : nil
        case .crashReport:
            return isFile ? library(["Logs/DiagnosticReports"], levels: 1...2) : nil
        case .installer:
            let downloads = "\(home)/Downloads"
            return isFile && Self.isInstaller(name) && Paths.depth(of: path, below: downloads) == 1 ? downloads : nil
        case .app:
            return isFolder && name.lowercased().hasSuffix(".app") ? appFolder(holding: path) : nil
        case .leftover:
            // Named after a group of apps. Only their signatures tell who is in it, and `LeftoverFinder` reads those.
            if let shared = library(["Group Containers"]) { return shared }
            if let agents = library(["LaunchAgents"]) { return isFile && name.hasSuffix(".plist") ? agents : nil }
            return finding.owners.contains { BundleID.owns($0.bundleID, itemNamed: name) } ? library(Self.leftoverFolders) : nil
        case .derivedData:
            return isFolder ? library(["Developer/Xcode/DerivedData"]) : nil
        case .archive:
            return isFolder && name.hasSuffix(".xcarchive") ? library(["Developer/Xcode/Archives"], levels: 2...2) : nil
        case .deviceSupport:
            return isFolder ? library(Self.deviceSupportFolders) : nil
        case .simulator:
            return isFolder && UUID(uuidString: name) != nil ? library(["Developer/CoreSimulator/Devices"]) : nil
        case .toolCache:
            return isFolder && ToolCache.all.contains { "\(home)/\($0.path)" == path } ? home : nil
        case .nodeModules:
            return isFolder && name == "node_modules" ? choices.projectFolders.map(real).first { isProject(path, in: $0) } : nil
        case .largeFile:
            return choices.largeFileFolders.map(real).first { isLargeFile(path, isFolder: isFolder, in: $0) }
        case .launchAgent:
            return isFile && name.hasSuffix(".plist") ? library(["LaunchAgents"]) : nil
        }
    }

    static func isInstaller(_ name: String) -> Bool {
        ["dmg", "pkg"].contains(URL(fileURLWithPath: name).pathExtension.lowercased())
    }

    /// A chosen folder with links in the home folder's own path followed, and no others.
    func real(_ folder: URL) -> String {
        guard folder.path != places.home.path else { return home }
        guard let depth = Paths.depth(of: folder.path, below: places.home.path) else { return folder.path }
        return ([home[...]] + Paths.parts(folder.path).suffix(depth)).joined(separator: "/")
    }

    func isHome(orInside path: String) -> Bool {
        path == home || Paths.depth(of: path, below: home) != nil
    }

    private func appFolder(holding path: String) -> String? {
        places.applications.map(real).first { root in
            guard let depth = Paths.depth(of: path, below: root), depth <= 3 else { return false }
            return !Paths.parts(path).suffix(depth).dropLast().contains { $0.lowercased().hasSuffix(".app") }
        }
    }

    private func isProject(_ path: String, in root: String) -> Bool {
        guard isHome(orInside: root), !isInLibrary(path), let depth = Paths.depth(of: path, below: root), let levels = Paths.depth(of: path, below: home) else { return false }
        return !Paths.parts(path).suffix(depth).dropLast().contains { $0 == "node_modules" || $0.hasPrefix(".") } && !isInPackage(path, levels: levels)
    }

    private func isLargeFile(_ path: String, isFolder: Bool, in root: String) -> Bool {
        guard let depth = Paths.depth(of: path, below: root), mayHoldLargeFiles(root) else { return false }
        let url = URL(fileURLWithPath: path)
        if isFolder, Package.isIrreplaceable(url.lastPathComponent) || !Package.isPackage(url) { return false }
        if Paths.parts(path).suffix(depth).contains(where: { $0.hasPrefix(".") }) { return false }
        if isInLibrary(path), !isInCloudFolder(root) { return false }
        return !isInPackage(path, levels: depth)
    }

    /// Whether one of the folders around an item is one that Finder shows as a file, such as an app.
    private func isInPackage(_ path: String, levels: Int) -> Bool {
        sequence(first: URL(fileURLWithPath: path).deletingLastPathComponent()) { $0.deletingLastPathComponent() }
            .prefix(levels - 1)
            .contains(where: Package.isPackage)
    }

    func mayHoldLargeFiles(_ root: String) -> Bool {
        isHome(orInside: root) || Paths.depth(of: root, below: places.volumes.path) != nil
    }

    func isInLibrary(_ path: String) -> Bool {
        Paths.depth(of: path, below: "\(home)/Library") != nil
    }

    func isInCloudFolder(_ path: String) -> Bool {
        Self.cloudFolders.contains { Paths.depth(of: path, below: "\(home)/Library/\($0)") != nil }
    }
}
