#if DEBUG
import AppKit

/// Takes a picture of every page with the demo's data, in light and dark, and quits.
@MainActor
struct ShotList {
    let model: AppModel
    let main: MainWindow
    let settings: HostWindow
    let welcome: HostWindow

    func run() {
        Task {
            do { try await takeAll() } catch { FileHandle.standardError.write(Data("shots: \(error)\n".utf8)) }
            NSApp.terminate(nil)
        }
    }

    private func takeAll() async throws {
        // Only an app without a Dock icon may draw its windows as active while another app has the keyboard.
        NSApp.setActivationPolicy(.accessory)
        main.window.orderFrontRegardless()
        try await save(main.window, "start")
        try await save(main.window, "scanning") {
            model.scanEverything()
            await settle { model.junk.phase == .scanning }
        }
        await settle { model.lists.allSatisfy { $0.phase == .done } && !model.apps.entries.isEmpty }
        for pane in Pane.allCases {
            model.pane = pane
            if pane == .apps { model.apps.choose(model.apps.entries.first { $0.app.ref.name == "Pinwheel" }, model.preferences.choices) }
            await settle { pane != .apps || model.apps.leftovers != nil }
            try await save(main.window, pane.title.lowercased().replacingOccurrences(of: " ", with: "-"))
        }
        model.isAskingForPro = true
        await settle { main.window.attachedSheet != nil }
        try await save(main.window, "pro")
        model.isAskingForPro = false
        model.pane = .junk
        await model.move(model.junk.tickedFindings)
        try await save(main.window, "trash")
        try await save(settings.window, "settings")
        try await save(welcome.window, "welcome")
    }

    private func save(_ window: NSWindow, _ name: String, prepare: () async -> Void = {}) async throws {
        for isDark in [false, true] {
            // A sheet takes its look from the app, not from the window below it.
            NSApp.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            await prepare()
            try await Shots.save(window, as: "\(name)-\(isDark ? "dark" : "light")", dark: isDark)
        }
    }

    /// The demo takes a moment to answer, as a real Mac does.
    private func settle(_ isReady: () -> Bool) async {
        for _ in 0..<600 where !isReady() { try? await Task.sleep(for: .milliseconds(100)) }
        try? await Task.sleep(for: .milliseconds(300))
    }
}
#endif
