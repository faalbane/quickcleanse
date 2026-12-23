import AppKit

/// Everything the window shows from, or opens in, other parts of macOS.
@MainActor
protocol Desktop: AnyObject {
    func icon(of app: AppRef) -> NSImage?
    /// Whether there is something to show in Finder or Quick Look. Tells the person when there is not.
    func canShow(_ url: URL) -> Bool
    func showInFinder(_ url: URL)
    func openTrash()
    func open(_ page: SettingsPage)
    func openLoginItems()
    func chooseFolders(_ message: String) -> [URL]
    func chooseApps(_ message: String) -> [AppRef]
}
