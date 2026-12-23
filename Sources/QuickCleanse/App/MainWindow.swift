import Combine
import SwiftUI

/// The window with the sidebar.
@MainActor
final class MainWindow: NSObject, NSWindowDelegate {
    let window: NSWindow
    private let model: AppModel
    private var titling: AnyCancellable?

    /// - Parameter isRemembered: whether it comes back where it was left. The demo leaves no traces.
    init(model: AppModel, isRemembered: Bool) {
        self.model = model
        let split = NSSplitViewController()
        let sidebar = NSSplitViewItem(sidebarWithViewController: Self.host(SidebarView(model: model, pro: model.pro)))
        sidebar.minimumThickness = 220
        sidebar.maximumThickness = 300
        let content = NSSplitViewItem(viewController: Self.host(ContentView(model: model)))
        content.minimumThickness = 700
        split.splitViewItems = [sidebar, content]

        window = NSWindow(contentViewController: split)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.minSize = NSSize(width: 940, height: 600)
        window.setContentSize(NSSize(width: 1060, height: 700))
        window.center()
        super.init()
        let toolbar = NSToolbar(identifier: "main")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.delegate = self
        if isRemembered { window.setFrameAutosaveName("main") }
        titling = model.$pane.sink { [window] in window.title = $0.title }
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        showAtLaunch()
    }

    /// macOS brings an app forward when it opens it, except when it was asked to open it in the background.
    func showAtLaunch() { window.makeKeyAndOrderFront(nil) }

    /// Also called when it opens and closes, but not when it opens behind other windows.
    func windowDidChangeOcclusionState(_ notification: Notification) {
        model.isWindowVisible = window.occlusionState.contains(.visible)
    }

    private static func host(_ view: some View) -> NSViewController {
        let controller = NSHostingController(rootView: view)
        // The window decides how large things are, not the view that happens to be in it.
        controller.sizingOptions = []
        return controller
    }
}

extension MainWindow: NSToolbarDelegate {
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [.toggleSidebar, .sidebarTrackingSeparator] }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarDefaultItemIdentifiers(toolbar) }

    /// macOS makes both items itself and never asks for them. But without this method it leaves the toolbar empty.
    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar isInserted: Bool) -> NSToolbarItem? { nil }
}
