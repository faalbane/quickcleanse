import AppKit
import UniformTypeIdentifiers

/// Finder, System Settings and the panels in which people choose things.
@MainActor
final class LiveDesktop: Desktop {
    private var icons: [String: NSImage] = [:]

    func icon(of app: AppRef) -> NSImage? {
        if let known = icons[app.bundleID] { return known }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icons[app.bundleID] = icon
        return icon
    }

    func canShow(_ url: URL) -> Bool {
        if (try? FileFacts(at: url)) != nil { return true }
        let alert = NSAlert()
        alert.messageText = "“\(url.lastPathComponent)” is no longer there"
        alert.informativeText = "Scan again to see what is there now."
        alert.runModal()
        return false
    }

    func showInFinder(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }

    func openTrash() { NSWorkspace.shared.open(Places.thisMac.home.appendingPathComponent(".Trash")) }

    func open(_ page: SettingsPage) { NSWorkspace.shared.open(page.url) }

    func openLoginItems() { LaunchAtLogin.openSystemSettings() }

    func chooseFolders(_ message: String) -> [URL] {
        choose(message) { panel in
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.directoryURL = Places.thisMac.home
        }
    }

    func chooseApps(_ message: String) -> [AppRef] {
        choose(message) { panel in
            panel.allowedContentTypes = [.application]
            panel.directoryURL = Places.thisMac.applications.first
        }
        .compactMap { url in
            Bundle(url: url)?.bundleIdentifier.map { AppRef(bundleID: $0, name: url.deletingPathExtension().lastPathComponent) }
        }
    }

    private func choose(_ message: String, _ prepare: (NSOpenPanel) -> Void) -> [URL] {
        let panel = NSOpenPanel()
        panel.message = message
        panel.prompt = "Choose"
        panel.allowsMultipleSelection = true
        prepare(panel)
        return panel.runModal() == .OK ? panel.urls : []
    }
}
