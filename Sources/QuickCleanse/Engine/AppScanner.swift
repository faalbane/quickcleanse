import Foundation

/// An installed app, and whether it can be uninstalled.
struct AppEntry: Identifiable, Hashable, Sendable {
    let app: InstalledApp
    let bytes: Int64
    let lastOpened: Date?
    /// What uninstalling moves to the Trash. Nil when the app has to stay.
    let finding: Finding?
    /// Why it has to stay, or why only Finder can move it.
    let refusal: Refusal?

    var id: URL { app.url }
}

struct AppScanner {
    let places: Places
    let rules: SafetyRules
    let lastOpened: @Sendable (URL) -> Date?

    func scan(_ report: (AppEntry) -> Void) {
        let appraiser = Appraiser(rules: rules)
        for app in AppCatalog.apps(in: places.applications) {
            let entry = entry(for: app, appraiser)
            // Its size is wrong when somebody stopped the count.
            if Task.isCancelled { return }
            report(entry)
        }
    }

    private func entry(for app: InstalledApp, _ appraiser: Appraiser) -> AppEntry {
        let opened = lastOpened(app.url)
        do throws(Refusal) {
            var finding = try appraiser.appraise(app.url, .app, name: app.ref.name, owners: [app.ref])
            finding.lastUsed = opened
            // An app from the App Store or an installer belongs to the administrator. Say so before anyone tries.
            let needsPassword = access(app.url.path, W_OK) != 0 && errno == EACCES
            return AppEntry(app: app, bytes: finding.bytes, lastOpened: opened, finding: finding, refusal: needsPassword ? .needsPassword : nil)
        } catch {
            return AppEntry(app: app, bytes: DiskUsage().measure(app.url).bytes, lastOpened: opened, finding: nil, refusal: error)
        }
    }
}
