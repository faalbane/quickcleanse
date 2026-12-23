import Foundation

/// What the person has set. Each setting has a key of its own, so that one that is missing or damaged
/// does not take the others with it.
@MainActor
final class Preferences: ObservableObject {
    @Published var choices: Choices { didSet { save(choices) } }
    @Published var showsMenuBarIcon: Bool { didSet { defaults.set(!showsMenuBarIcon, forKey: Key.hidesMenuBarIcon) } }
    @Published var hasSeenWelcome: Bool { didSet { defaults.set(hasSeenWelcome, forKey: Key.hasSeenWelcome) } }

    private enum Key {
        static let keepApps = "keepApps", keepFolders = "keepFolders", projectFolders = "projectFolders", largeFileFolders = "largeFileFolders"
        static let hidesMenuBarIcon = "hidesMenuBarIcon", hasSeenWelcome = "hasSeenWelcome"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        func folders(_ key: String) -> [URL] {
            (defaults.stringArray(forKey: key) ?? []).filter { $0.hasPrefix("/") }.map { URL(fileURLWithPath: $0) }
        }
        let apps = (defaults.array(forKey: Key.keepApps) ?? []).compactMap { $0 as? [String: String] }.compactMap { saved in
            saved["id"].map { AppRef(bundleID: $0, name: saved["name"] ?? $0) }
        }
        choices = Choices(
            keep: KeepList(apps: apps, folders: folders(Key.keepFolders)),
            projectFolders: folders(Key.projectFolders), largeFileFolders: folders(Key.largeFileFolders)
        )
        showsMenuBarIcon = !defaults.bool(forKey: Key.hidesMenuBarIcon)
        hasSeenWelcome = defaults.bool(forKey: Key.hasSeenWelcome)
    }

    private func save(_ choices: Choices) {
        defaults.set(choices.keep.apps.map { ["id": $0.bundleID, "name": $0.name] }, forKey: Key.keepApps)
        defaults.set(choices.keep.folders.map(\.path), forKey: Key.keepFolders)
        defaults.set(choices.projectFolders.map(\.path), forKey: Key.projectFolders)
        defaults.set(choices.largeFileFolders.map(\.path), forKey: Key.largeFileFolders)
    }
}
