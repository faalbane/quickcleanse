import AppKit

/// The apps that are open now.
struct SystemApps: OpenApps {
    func list() -> [AppRef] {
        let apps = NSWorkspace.shared.runningApplications.compactMap(\.ref)
        // A build started in Terminal uses the same files as Xcode.
        return ProcessTable.isRunning("xcodebuild") ? apps + [.xcode] : apps
    }

    func programs() -> [RunningProgram] { ProcessTable.programs() }

    func quit(_ program: RunningProgram) {
        guard NSRunningApplication(processIdentifier: program.id)?.terminate() != true else { return }
        ProcessTable.quit(program)
    }

    static func url(of id: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }

    /// Those with something to quit: not the parts of macOS, and not QuickCleanse.
    static func quittable() -> [OpenApp] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy != .prohibited, app != .current, let ref = app.ref, let path = app.bundleURL?.path,
                  !path.hasPrefix("/System/Library/"), !path.hasPrefix("/usr/")
            else { return nil }
            return OpenApp(ref: ref, path: path)
        }
    }

    static func quit(_ app: AppRef) {
        for open in NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID) where open != .current { open.terminate() }
    }
}

private extension NSRunningApplication {
    var ref: AppRef? {
        bundleIdentifier.map { AppRef(bundleID: $0, name: bundleURL?.deletingPathExtension().lastPathComponent ?? localizedName ?? $0) }
    }
}
