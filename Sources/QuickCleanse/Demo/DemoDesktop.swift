import AppKit
import SwiftUI

/// Draws icons for the made-up apps. There is nothing behind them to open.
@MainActor
final class DemoDesktop: Desktop {
    private var icons: [String: NSImage] = [:]

    func icon(of app: AppRef) -> NSImage? {
        if let known = icons[app.bundleID] { return known }
        guard let look = DemoData.apps.first(where: { $0.ref == app }) else { return nil }
        let renderer = ImageRenderer(content: DemoIcon(app: look))
        renderer.scale = 2
        icons[app.bundleID] = renderer.nsImage
        return renderer.nsImage
    }

    func canShow(_ url: URL) -> Bool {
        explain()
        return false
    }

    func showInFinder(_ url: URL) { explain() }
    func openTrash() { explain() }
    func open(_ page: SettingsPage) { explain() }
    func openLoginItems() { explain() }

    func chooseFolders(_ message: String) -> [URL] {
        explain()
        return []
    }

    func chooseApps(_ message: String) -> [AppRef] {
        explain()
        return []
    }

    private func explain() {
        let alert = NSAlert()
        alert.messageText = "This is a demo"
        alert.informativeText = "The Mac you see here is made up, so there is nothing behind this button."
        alert.runModal()
    }
}

private struct DemoIcon: View {
    let app: DemoApp

    var body: some View {
        Image(systemName: app.symbol)
            .font(.system(size: 26, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: 52, height: 52)
            .background(LinearGradient(colors: [Color(hex: app.colors.0), Color(hex: app.colors.1)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(6)
    }
}
