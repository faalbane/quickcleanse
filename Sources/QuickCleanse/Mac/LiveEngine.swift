import Foundation

/// The engine on a real Mac. Every call works away from the main thread.
struct LiveEngine: Engine {
    private let places = Places.thisMac
    private let commands = SystemCommands()

    private func rules(_ choices: Choices) -> SafetyRules {
        SafetyRules(places: places, choices: choices, openApps: SystemApps())
    }

    private func remover(_ choices: Choices = Choices(), _ itemDone: @escaping ItemReport = { _ in }) -> Remover {
        Remover(rules: rules(choices), files: SystemTrash(), agents: Launchctl(commands: commands), itemDone: itemDone)
    }

    // MARK: Looking

    func findings(_ scan: Scan, _ choices: Choices) -> AsyncStream<ScanEvent> {
        let places = places, rules = rules(choices), commands = commands
        return stream { report in
            switch scan {
            case .junk:
                JunkScanner(places: places, rules: rules, now: Date()).scan(report)
            case .developer:
                DeveloperScanner(places: places, rules: rules, now: Date(), unavailableSimulators: { InstalledSimulators.unavailable(commands) }).scan(report)
            case .largeFiles:
                LargeFileScanner(rules: rules, lastOpened: Metadata.lastOpened).scan(report)
            }
        }
    }

    func apps(_ choices: Choices) -> AsyncStream<AppEntry> {
        let scanner = AppScanner(places: places, rules: rules(choices), lastOpened: Metadata.lastOpened)
        return stream { scanner.scan($0) }
    }

    func leftovers(of app: InstalledApp, _ choices: Choices) async -> [Finding] {
        await inBackground {
            LeftoverFinder(places: places, rules: rules(choices), apps: AppCatalog.apps(in: places.applications), groupsOfApp: Metadata.groups, appWithID: SystemApps.url)
                .leftovers(of: app)
        }
    }

    func startupItems(_ choices: Choices) async -> [StartupItem] {
        await inBackground { StartupScanner(places: places, rules: rules(choices), agents: Launchctl(commands: commands)).items() }
    }

    func memory() async -> [AppMemory] {
        await inBackground { MemoryTable.rows(for: SystemApps.quittable(), from: ProcessTable.usage()) }
    }

    func health() async -> Health {
        await inBackground { SystemHealth.read(home: places.home) }
    }

    // MARK: Changing

    func moveToTrash(_ findings: [Finding], _ choices: Choices, pro: Bool, each: @escaping ItemReport) async throws -> Outcome {
        try await inBackground { Result { try remover(choices, each).moveToTrash(findings, pro: pro) } }.get()
    }

    func uninstall(_ app: Finding, leftovers: [Finding], _ choices: Choices, each: @escaping ItemReport) async -> Outcome {
        await inBackground { remover(choices, each).uninstall(app, leftovers: leftovers) }
    }

    func putBack(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome {
        await inBackground { remover(Choices(), each).putBack(items) }
    }

    func deleteForGood(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome {
        await inBackground { remover(Choices(), each).deleteForGood(items) }
    }

    func stillInTrash(_ items: [TrashedItem]) async -> [TrashedItem] {
        await inBackground { remover().stillInTrash(items) }
    }

    func switchStartup(_ item: StartupItem, on: Bool, _ choices: Choices, pro: Bool) async throws {
        let change = StartupSwitch(rules: rules(choices), agents: Launchctl(commands: commands))
        try await inBackground { Result { try change.set(item, on: on, pro: pro) } }.get()
    }

    func canOpen(_ folder: URL) async -> Bool {
        await inBackground { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil }
    }

    func state(of app: InstalledApp) async -> AppState {
        if SystemApps().list().contains(where: app.ref.isSame) { return .open }
        if FileManager.default.fileExists(atPath: app.url.path) { return .closed }
        return await inBackground { AppCatalog.holds(app.ref, in: places.applications) } ? .closed : .gone
    }

    func quit(_ app: AppRef) async { SystemApps.quit(app) }

    // MARK: Threads

    /// Stops when the task that listens is cancelled.
    private func stream<Event: Sendable>(_ scan: @escaping @Sendable (_ report: (Event) -> Void) -> Void) -> AsyncStream<Event> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .userInitiated) {
                scan { continuation.yield($0) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func inBackground<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        let task = Task.detached(priority: .userInitiated, operation: work)
        return await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    }
}
