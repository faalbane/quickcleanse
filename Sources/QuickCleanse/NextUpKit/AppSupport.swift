import AppKit
import ServiceManagement

enum NextUp {
    #if APPSTORE
    // Pages without prices. An app from the App Store may not lead to another way of paying.
    static let privacy = URL(string: "https://nextuptechnologies.co/app-privacy")!
    static let help = URL(string: "https://nextuptechnologies.co/app-support")!
    #else
    static let macApps = URL(string: "https://nextuptechnologies.co/mac")!
    static let pricing = URL(string: "https://nextuptechnologies.co/mac#pricing")!
    static let privacy = URL(string: "https://nextuptechnologies.co/mac-privacy")!
    static let coffee = URL(string: "https://buymeacoffee.com/faalbane")!
    static let releases = URL(string: "https://github.com/faalbane/quickcleanse/releases/latest")!
    static let help = URL(string: "https://github.com/faalbane/quickcleanse/issues")!
    #endif

    static var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? ProcessInfo.processInfo.processName
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development build"
    }

    /// Started with `--demo`: show made-up data, ask for no permission and save nothing. For
    /// screenshots and for App Review.
    static let isDemo = CommandLine.arguments.contains("--demo")
}

/// Settings saved by a version of the app that had another bundle ID.
enum LegacySettings {
    /// Copies them over once. Call it before anything reads or registers defaults. Settings already
    /// saved under the new ID win, and the old ones are left where they are.
    static func adopt(from oldID: String, into newID: String? = Bundle.main.bundleIdentifier, using defaults: UserDefaults = .standard) {
        guard let newID, newID != oldID else { return }
        let marker = "adoptedSettingsFrom.\(oldID)"
        let current = defaults.persistentDomain(forName: newID) ?? [:]
        guard current[marker] == nil else { return }
        var merged = defaults.persistentDomain(forName: oldID) ?? [:]
        merged.merge(current) { _, new in new }
        merged[marker] = true
        defaults.setPersistentDomain(merged, forName: newID)
    }
}

/// The "Open at login" switch, backed by System Settings > General > Login Items.
enum LaunchAtLogin {
    enum State { case on, off, needsApproval }

    static var state: State {
        switch SMAppService.mainApp.status {
        case .enabled: return .on
        case .requiresApproval: return .needsApproval
        default: return .off
        }
    }

    static func set(_ on: Bool) throws {
        if on {
            try SMAppService.mainApp.register()
        } else if state != .off {
            try SMAppService.mainApp.unregister()
        }
    }

    static func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

@MainActor
enum SingleInstance {
    /// True when another copy is already running. That one shows itself, and this one should quit.
    static func handOver() -> Bool {
        guard let id = Bundle.main.bundleIdentifier, !NextUp.isDemo else { return false }
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: id)
        guard let other = running.first(where: { $0 != .current && !$0.isTerminated }) else { return false }
        // Opening an app that already runs makes it show a window. Activating one without a Dock icon shows nothing.
        if let bundle = other.bundleURL { NSWorkspace.shared.open(bundle) }
        return true
    }
}
