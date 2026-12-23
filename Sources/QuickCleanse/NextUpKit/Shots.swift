#if DEBUG
import AppKit
@preconcurrency import ScreenCaptureKit

/// Pictures of the app's own windows, for the README and the website. Debug builds only:
///
///     swift run <App> --demo --shots <folder>
///
/// An app may capture its own windows without the Screen Recording permission.
@MainActor
enum Shots {
    static var folder: URL? {
        guard NextUp.isDemo, let flag = CommandLine.arguments.firstIndex(of: "--shots"), flag + 1 < CommandLine.arguments.count else { return nil }
        return URL(fileURLWithPath: CommandLine.arguments[flag + 1], isDirectory: true)
    }

    /// Saves `<name>.png` at twice the size, in a light or dark look. A plain backdrop goes behind
    /// the window first, so that nothing on the real desktop shows through its glass. The window does
    /// not have to be the active one, so nobody working on this Mac loses the keyboard.
    static func save(_ window: NSWindow, as name: String, dark: Bool) async throws {
        guard let folder, #available(macOS 14.4, *) else { return }
        // Without a bundle, macOS shows a folder as the app's icon.
        if let icon = NSImage(contentsOfFile: "Resources/AppIcon.icns") { NSApp.applicationIconImage = icon }
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.orderFrontRegardless()
        let backdrop = NSWindow(contentRect: window.frame.insetBy(dx: -80, dy: -80), styleMask: .borderless, backing: .buffered, defer: false)
        backdrop.isReleasedWhenClosed = false
        backdrop.backgroundColor = dark ? NSColor(red: 0.10, green: 0.14, blue: 0.13, alpha: 1) : NSColor(red: 0.86, green: 0.90, blue: 0.87, alpha: 1)
        backdrop.level = window.level
        backdrop.order(.below, relativeTo: window.windowNumber)
        defer { backdrop.close() }
        try await Task.sleep(for: .seconds(1.5))
        // Scroll bars show up when a window opens, and with some mice they stay.
        window.contentView?.hideScrollBars()
        if window.styleMask.contains(.titled) { window.lookActive() }
        try await Task.sleep(for: .milliseconds(400)) // pop-up buttons are drawn again

        let content = try await SCShareableContent.currentProcess
        guard let target = content.windows.first(where: { $0.windowID == CGWindowID(window.windowNumber) }) else { return }
        let settings = SCStreamConfiguration()
        settings.width = Int(window.frame.width * 2)
        settings.height = Int(window.frame.height * 2)
        settings.ignoreShadowsSingleWindow = true
        settings.showsCursor = false
        settings.colorSpaceName = CGColorSpace.sRGB // looks the same in every browser
        settings.backgroundColor = .clear
        let image = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: target), configuration: settings)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("\(name).png"))
    }
}

private extension NSView {
    func hideScrollBars() {
        (self as? NSScrollView)?.verticalScroller?.alphaValue = 0
        for view in subviews { view.hideScrollBars() }
    }
}

private extension NSWindow {
    /// Draws it with the colors of the window in front. AppKit has no public way to do that.
    func lookActive() {
        setValue(true, forKey: "hasActiveAppearance")
        perform(Selector(("acquireKeyAppearance")))
    }
}
#endif
