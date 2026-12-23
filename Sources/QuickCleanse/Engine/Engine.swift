import Foundation

enum Scan: CaseIterable, Sendable { case junk, developer, largeFiles }

enum AppState: Sendable {
    case closed, open
    /// No longer among the installed apps, for example because the person moved it to the Trash in Finder.
    case gone
}

typealias ItemReport = @Sendable (TrashedItem) -> Void

/// Everything the window asks of the Mac. The real one reads disks. The demo makes it all up.
protocol Engine: Sendable {
    func findings(_ scan: Scan, _ choices: Choices) -> AsyncStream<ScanEvent>
    func apps(_ choices: Choices) -> AsyncStream<AppEntry>
    func leftovers(of app: InstalledApp, _ choices: Choices) async -> [Finding]
    func startupItems(_ choices: Choices) async -> [StartupItem]
    func memory() async -> [AppMemory]
    func health() async -> Health

    // These four report each item as soon as it is done, before they start the next one.
    func moveToTrash(_ findings: [Finding], _ choices: Choices, pro: Bool, each: @escaping ItemReport) async throws -> Outcome
    func uninstall(_ app: Finding, leftovers: [Finding], _ choices: Choices, each: @escaping ItemReport) async -> Outcome
    func putBack(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome
    func deleteForGood(_ items: [TrashedItem], each: @escaping ItemReport) async -> Outcome
    func stillInTrash(_ items: [TrashedItem]) async -> [TrashedItem]
    func switchStartup(_ item: StartupItem, on: Bool, _ choices: Choices, pro: Bool) async throws

    /// Whether macOS lets QuickCleanse look into this folder now.
    func canOpen(_ folder: URL) async -> Bool
    func state(of app: InstalledApp) async -> AppState
    /// Asks the app to quit. It can still ask to save.
    func quit(_ app: AppRef) async
}
