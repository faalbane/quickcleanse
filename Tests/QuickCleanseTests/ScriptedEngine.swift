import AppKit
@testable import QuickCleanse

/// An engine that says what a test tells it to, and remembers what it was asked.
final class ScriptedEngine: Engine, @unchecked Sendable {
    var events: [Scan: [ScanEvent]] = [:]
    /// A scan that never ends by itself.
    var isEndless = false
    var refusals: [URL: Refusal] = [:]
    var opened: Set<URL> = []
    var appState = AppState.closed
    var appFiles: [Finding] = []
    var installed: [AppEntry] = []
    /// Called before each item moves.
    var beforeEach: @Sendable (Finding) async -> Void = { _ in }

    private let lock = NSLock()
    private var log: [String] = []

    var calls: [String] { lock.withLock { log } }

    private func note(_ call: String) { lock.withLock { log.append(call) } }

    func findings(_ scan: Scan, _ choices: Choices) -> AsyncStream<ScanEvent> {
        note("scan \(scan)")
        return AsyncStream { continuation in
            events[scan]?.forEach { continuation.yield($0) }
            if !isEndless { continuation.finish() }
        }
    }

    func apps(_ choices: Choices) -> AsyncStream<AppEntry> { AsyncStream { continuation in
        installed.forEach { continuation.yield($0) }
        continuation.finish()
    } }
    func leftovers(of app: InstalledApp, _ choices: Choices) async -> [Finding] { appFiles }
    func startupItems(_ choices: Choices) async -> [StartupItem] { [] }
    func memory() async -> [AppMemory] { [] }
    func health() async -> Health { Health() }

    func moveToTrash(_ findings: [Finding], _ choices: Choices, pro: Bool, each: @escaping ItemReport) async throws -> Outcome {
        guard pro || !findings.contains(where: \.category.needsPro) else { throw ProRequired() }
        note("move \(findings.count)")
        return await move(findings, each)
    }

    func uninstall(_ app: Finding, leftovers: [Finding], _ choices: Choices, each: @escaping ItemReport) async -> Outcome { await move([app] + leftovers, each) }

    func putBack(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome {
        note("put back \(items.count)")
        return await answer(items, each)
    }

    func deleteForGood(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome {
        note("delete \(items.map(\.name).joined(separator: ", "))")
        return await answer(items, each)
    }

    func stillInTrash(_ items: [TrashedItem]) async -> [TrashedItem] { items.filter { refusals[$0.original] != .gone } }
    func switchStartup(_ item: StartupItem, on: Bool, _ choices: Choices, pro: Bool) async throws { note("switch \(item.label) \(on)") }
    func canOpen(_ folder: URL) async -> Bool { opened.contains(folder) }
    func state(of app: InstalledApp) async -> AppState { appState }
    func quit(_ app: AppRef) async { note("quit \(app.name)") }

    private func move(_ findings: [Finding], _ each: ItemReport) async -> Outcome {
        var outcome = Outcome()
        for finding in findings {
            if Task.isCancelled { break }
            await beforeEach(finding)
            if let reason = refusals[finding.url] {
                outcome.skipped.append(Skipped(name: finding.name, url: finding.url, reason: reason))
                continue
            }
            let item = TrashedItem(name: finding.name, category: finding.category, bytes: finding.bytes, original: finding.url,
                                   trashed: URL(fileURLWithPath: "/x/.Trash/\(finding.name)"), identity: finding.identity)
            await MainActor.run { each(item) }
            outcome.done.append(item)
        }
        return outcome
    }

    @MainActor private func answer(_ items: [TrashedItem], _ each: ItemReport) -> Outcome {
        let done = items.filter { refusals[$0.original] == nil }
        done.forEach(each)
        return Outcome(done: done, skipped: items.compactMap { item in refusals[item.original].map { Skipped(name: item.name, url: item.trashed, reason: $0) } })
    }
}

extension Finding {
    static func made(_ name: String, _ category: QuickCleanse.Category = .cache, bytes: Int64 = 100, owners: [AppRef] = [], isTicked: Bool = true) -> Finding {
        Finding(url: URL(fileURLWithPath: "/x/\(name)"), category: category, name: name, bytes: bytes, owners: owners, isTicked: isTicked, identity: FileIdentity(stat()))
    }
}

/// Finder and System Settings, without either.
@MainActor
final class SilentDesktop: Desktop {
    var folders: [URL] = []

    func icon(of app: AppRef) -> NSImage? { nil }
    func canShow(_ url: URL) -> Bool { true }
    func showInFinder(_ url: URL) {}
    func openTrash() {}
    func open(_ page: SettingsPage) {}
    func openLoginItems() {}
    func chooseFolders(_ message: String) -> [URL] { folders }
    func chooseApps(_ message: String) -> [AppRef] { [] }
}
