import Foundation

struct InstalledApp: Identifiable, Hashable, Sendable {
    let url: URL
    let ref: AppRef
    let version: String?

    var id: URL { url }
}

/// The apps a person can uninstall. Apple's own are left out, and so is QuickCleanse.
enum AppCatalog {
    static func apps(in folders: [URL]) -> [InstalledApp] {
        folders.flatMap { apps(in: $0, levels: 3) }
            .sorted { $0.ref.name.localizedStandardCompare($1.ref.name) == .orderedAscending }
    }

    static func holds(_ app: AppRef, in folders: [URL]) -> Bool { apps(in: folders).contains { $0.ref.isSame(as: app) } }

    /// Some apps come in a folder of their own, a few in a folder in that.
    private static func apps(in folder: URL, levels: Int) -> [InstalledApp] {
        guard levels > 0 else { return [] }
        return Folder.contents(of: folder) { _ in }.flatMap { url -> [InstalledApp] in
            guard (try? FileFacts(at: url))?.identity.kind == .folder else { return [] }
            guard url.pathExtension.lowercased() == "app" else { return apps(in: url, levels: levels - 1) }
            return read(url).map { [$0] } ?? []
        }
    }

    private static func read(_ url: URL) -> InstalledApp? {
        // The second is where apps made for iPhone and iPad keep it.
        let info = ["Contents/Info.plist", "WrappedBundle/Info.plist"].lazy
            .compactMap { try? Data(contentsOf: url.appendingPathComponent($0)) }
            .compactMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] }
            .first
        guard let info, let id = info["CFBundleIdentifier"] as? String,
              !BundleID.isApple(id), id.lowercased() != BundleID.quickCleanse
        else { return nil }
        // People know an app by its name in Finder, which is not always the one in its Info.plist.
        let name = url.deletingPathExtension().lastPathComponent
        return InstalledApp(url: url, ref: AppRef(bundleID: id, name: name), version: info["CFBundleShortVersionString"] as? String)
    }
}
