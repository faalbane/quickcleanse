import Foundation

/// Plays the part of a Mac. Everything works, and nothing outside this actor changes.
actor DemoEngine: Engine {
    /// Long enough to see how a scan looks.
    private let pause: Duration
    private var gone: Set<URL> = []
    private var closedApps: Set<AppRef> = []
    private var switches: [String: Bool] = [:]

    init(pause: Duration = .milliseconds(90)) { self.pause = pause }

    // MARK: Looking

    nonisolated func findings(_ scan: Scan, _ choices: Choices) -> AsyncStream<ScanEvent> {
        stream { engine, send in
            send(.looking(Self.firstPlace[scan]!))
            for finding in await engine.left(DemoData.findings(scan)) where Self.isWanted(finding, choices) {
                try await Task.sleep(for: engine.pause)
                send(.found(finding))
            }
        }
    }

    nonisolated func apps(_ choices: Choices) -> AsyncStream<AppEntry> {
        stream { engine, send in
            for entry in DemoData.entries() where await !engine.isGone(entry.app.url) { send(entry) }
        }
    }

    func leftovers(of app: InstalledApp, _ choices: Choices) -> [Finding] { left(DemoData.leftovers(of: app.ref)) }

    func startupItems(_ choices: Choices) -> [StartupItem] {
        DemoData.startupItems().filter { !gone.contains($0.url) }.map { item in
            StartupItem(url: item.url, place: item.place, label: item.label, name: item.name, program: item.program, isProgramMissing: item.isProgramMissing,
                        isOn: switches[item.label] ?? item.isOn, owners: item.owners, canSwitch: item.canSwitch, finding: item.finding)
        }
    }

    func memory() -> [AppMemory] { DemoData.memory().filter { $0.app.map(isOpen) ?? true } }

    func health() -> Health { DemoData.health }

    // MARK: Changing

    func moveToTrash(_ findings: [Finding], _ choices: Choices, pro: Bool, each: @escaping ItemReport) async throws -> Outcome {
        guard pro || !findings.contains(where: \.category.needsPro) else { throw ProRequired() }
        return await move(findings, each)
    }

    func uninstall(_ app: Finding, leftovers: [Finding], _ choices: Choices, each: @escaping ItemReport) async -> Outcome { await move([app] + leftovers, each) }

    func putBack(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome {
        gone.subtract(items.map(\.original))
        return await done(items, each)
    }

    func deleteForGood(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome { await done(items, each) }

    func stillInTrash(_ items: [TrashedItem]) -> [TrashedItem] { items }

    func switchStartup(_ item: StartupItem, on: Bool, _ choices: Choices, pro: Bool) throws {
        guard pro else { throw ProRequired() }
        switches[item.label] = on
    }

    func canOpen(_ folder: URL) -> Bool { true }

    func state(of app: InstalledApp) -> AppState { isGone(app.url) ? .gone : isOpen(app.ref) ? .open : .closed }

    func quit(_ app: AppRef) { closedApps.insert(app) }

    // MARK: Inside

    /// What is on the keep list, or in a folder nobody chose, does not come up on a real Mac either.
    private static func isWanted(_ finding: Finding, _ choices: Choices) -> Bool {
        let path = finding.url.path
        if choices.keep.app(among: finding.owners) != nil || choices.keep.folders.contains(where: { Paths.overlap($0.path, path) }) { return false }
        switch finding.category {
        case .nodeModules: return choices.projectFolders.contains { Paths.depth(of: path, below: $0.path) != nil }
        case .largeFile: return choices.largeFileFolders.contains { Paths.depth(of: path, below: $0.path) != nil }
        default: return true
        }
    }

    private static let firstPlace: [Scan: String] = [.junk: "caches", .developer: "Xcode builds", .largeFiles: "Movies"]

    private func isOpen(_ app: AppRef) -> Bool { DemoData.openApps.contains(app) && !closedApps.contains(app) }

    private func isGone(_ url: URL) -> Bool { gone.contains(url) }

    private func left(_ findings: [Finding]) -> [Finding] { findings.filter { !gone.contains($0.url) } }

    private func move(_ findings: [Finding], _ each: @escaping ItemReport) async -> Outcome {
        try? await Task.sleep(for: pause * 7)
        gone.formUnion(findings.map(\.url))
        return await done(findings.map {
            TrashedItem(name: $0.name, category: $0.category, bytes: $0.bytes, original: $0.url, trashed: DemoData.places.home.appendingPathComponent(".Trash/\(UUID().uuidString)"), identity: $0.identity)
        }, each)
    }

    /// On the main thread, because the settings of the demo are not made for several.
    @MainActor private func done(_ items: [TrashedItem], _ each: ItemReport) -> Outcome {
        items.forEach(each)
        return Outcome(done: items)
    }

    private nonisolated func stream<Event: Sendable>(_ work: @escaping @Sendable (DemoEngine, @Sendable (Event) -> Void) async throws -> Void) -> AsyncStream<Event> {
        AsyncStream { continuation in
            let task = Task {
                try? await work(self) { continuation.yield($0) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
