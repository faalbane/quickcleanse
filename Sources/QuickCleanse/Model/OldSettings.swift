import Foundation

/// The settings of the first QuickCleanse. Two of them still mean something: the apps it was told to leave
/// alone, and where its floating button was.
@MainActor
enum OldSettings {
    static let bundleID = "com.local.QuickCleanse"
    static let key = "QuickCleanse.Settings.v1"

    private struct Saved: Decodable {
        let protectedApps: [String]?
        let customX: Double?
        let customY: Double?
    }

    /// Call it after `LegacySettings.adopt`, which copies the old settings over as they were.
    static func carryOver(in defaults: UserDefaults, to preferences: Preferences, installed: () -> [AppRef]) {
        guard let data = defaults.data(forKey: key) else { return }
        defaults.removeObject(forKey: key)
        guard let old = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        // It knew apps by name only, and some of its names were never installed here.
        let kept = installed().filter { app in (old.protectedApps ?? []).contains { isName($0, of: app) } }
        preferences.choices.keep.apps += kept.filter { app in !preferences.choices.keep.apps.contains(where: app.isSame) }
        if let x = old.customX, let y = old.customY, defaults.string(forKey: FloatingButton.positionKey) == nil {
            defaults.set(NSStringFromPoint(CGPoint(x: x, y: y)), forKey: FloatingButton.positionKey)
        }
    }

    /// "Chrome" stands for "Google Chrome", but "Arc" does not stand for "Archiver".
    private static func isName(_ name: String, of app: AppRef) -> Bool {
        let name = name.trimmingCharacters(in: .whitespaces).lowercased()
        return !name.isEmpty && " \(app.name.lowercased()) ".contains(" \(name) ")
    }
}
