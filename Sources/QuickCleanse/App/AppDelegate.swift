import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel!
    private var main: MainWindow!
    private var button: FloatingPanel!
    private var status: StatusMenu?
    private var welcome: HostWindow?
    private var settings: HostWindow?
    private var watching: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !SingleInstance.handOver() else { return NSApp.terminate(nil) }
        let options = LaunchOptions(CommandLine.arguments)
        let defaults = NextUp.isDemo ? MemoryDefaults() : .standard
        if !NextUp.isDemo { LegacySettings.adopt(from: OldSettings.bundleID) }
        let preferences = Preferences(defaults: defaults)
        if NextUp.isDemo { preferences.choices = DemoData.choices }
        OldSettings.carryOver(in: defaults, to: preferences) { AppCatalog.apps(in: Places.thisMac.applications).map(\.ref) }

        let pro = ProAccess(license: LicenseStore(product: .quickCleanse, defaults: defaults), isIncluded: NextUp.isDemo && options.hasPro)
        model = NextUp.isDemo
            ? AppModel(engine: DemoEngine(), places: DemoData.places, desktop: DemoDesktop(), preferences: preferences, pro: pro, defaults: defaults, pane: options.section ?? .overview)
            : AppModel(engine: LiveEngine(), places: .thisMac, desktop: LiveDesktop(), preferences: preferences, pro: pro, defaults: defaults)
        main = MainWindow(model: model, isRemembered: !NextUp.isDemo)
        button = FloatingButton.make(defaults: defaults) { [weak self] in self?.main.show() }
        button.showIfWanted()
        watching = preferences.$showsMenuBarIcon.sink { [weak self] isWanted in self?.showStatusMenu(isWanted) }
        installMenus()
        open(isDemo: NextUp.isDemo)
    }

    private func open(isDemo: Bool) {
        #if DEBUG
        if Shots.folder != nil { return ShotList(model: model, main: main, settings: settingsWindow(), welcome: welcomeWindow()).run() }
        #endif
        if isDemo {
            main.showAtLaunch()
            model.scanEverything()
        } else if !model.preferences.hasSeenWelcome {
            welcome = welcomeWindow()
            welcome?.show()
        } else if !Self.wasOpenedAtLogin {
            main.showAtLaunch()
        }
    }

    // MARK: Windows

    private func welcomeWindow() -> HostWindow {
        HostWindow(title: "Welcome") { [weak self] in
            WelcomeView(title: "See what is filling up your Mac", points: [
                .init(symbol: "eye", title: "You see everything first", text: "Every file is on a list before anything happens to it."),
                .init(symbol: "trash", title: "Cleaning moves things to the Trash", text: "Put them back with one click, or delete them for good when you are sure."),
                .init(symbol: "lock", title: "Nothing leaves your Mac", text: "QuickCleanse has no account and sends nothing anywhere."),
            ], button: "Scan my Mac", start: { self?.start() }, extra: {
                Text("macOS will ask if QuickCleanse may look in your Downloads folder. That is where old installers pile up. Everything else works without it.")
                    .font(.callout).foregroundStyle(Color.softText).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }).tint(Look.action)
        }
    }

    private func start() {
        model.preferences.hasSeenWelcome = true
        main.show()
        welcome?.close()
        welcome = nil
        model.scanEverything()
    }

    private func settingsWindow() -> HostWindow {
        HostWindow(title: "Settings") { SettingsView(model: model, preferences: model.preferences, pro: model.pro, button: button) }
    }

    private func showSettings() {
        let window = settings ?? settingsWindow()
        settings = window
        window.show()
    }

    // MARK: Menus

    private func showStatusMenu(_ isWanted: Bool) {
        status = isWanted ? StatusMenu(numbers: model.numbers, open: { [weak self] in self?.main.show() }, settings: { [weak self] in self?.showSettings() }) : nil
    }

    private func installMenus() {
        NextUpMenu.installMainMenu { [weak self] in self?.showSettings() }
        let go = NSMenu(title: "Go")
        for (index, pane) in Pane.allCases.enumerated() {
            go.addItem(ActionItem(pane.title, key: "\(index + 1)") { [weak self] in
                self?.model.pane = pane
                self?.main.show()
            })
        }
        go.addItem(.separator())
        go.addItem(ActionItem("Scan", key: "r") { [weak self] in
            self?.main.show()
            self?.model.scanEverything()
        })
        let holder = NSMenuItem()
        holder.submenu = go
        NSApp.mainMenu?.insertItem(holder, at: max(0, (NSApp.mainMenu?.items.count ?? 1) - 1))
    }

    // MARK: The app as a whole

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { (welcome?.show ?? main.show)() }
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard let model else { return }
        Task { await model.becameActive() }
    }

    /// Without its icon in the menu bar and without the floating button, there is nothing left to open it with.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        guard let model, let button, welcome == nil else { return false }
        return !model.preferences.showsMenuBarIcon && !button.isShown
    }

    /// Quitting in the middle of a move would lose what is on its way to the Trash.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let trash = model?.trash, trash.work != nil else { return .terminateNow }
        Task {
            await trash.finish()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    /// Nobody asked for a window when macOS opened the app.
    private static var wasOpenedAtLogin: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent, event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}
