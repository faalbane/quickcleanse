import Combine
import Foundation

/// Connects the window to the engine. Every button ends up here.
@MainActor
final class AppModel: ObservableObject {
    @Published var pane: Pane
    /// Nothing is watched or refreshed while the window is out of sight.
    @Published var isWindowVisible = false
    @Published var isAskingForPro = false
    @Published var folderProblem: String?
    /// The file that Quick Look shows.
    @Published var previewed: URL?

    let places: Places
    let desktop: any Desktop
    let preferences: Preferences
    let pro: ProAccess
    let trash: TrashModel
    let junk = FindingList(.junk), developer = FindingList(.developer), largeFiles = FindingList(.largeFiles)
    let apps: AppsModel
    let startup: StartupModel
    let numbers: LiveNumbers

    private let engine: any Engine
    private var scanning: Task<Void, Never>?
    private var watching: AnyCancellable?

    init(engine: any Engine, places: Places, desktop: any Desktop, preferences: Preferences, pro: ProAccess, defaults: UserDefaults, pane: Pane = .overview) {
        self.engine = engine
        self.places = places
        self.desktop = desktop
        self.preferences = preferences
        self.pro = pro
        self.pane = pane
        trash = TrashModel(engine: engine, defaults: defaults)
        apps = AppsModel(engine: engine)
        startup = StartupModel(engine: engine)
        numbers = LiveNumbers(engine: engine)
        watching = preferences.$choices.map(\.keep).removeDuplicates().dropFirst().sink { [weak self] in self?.respect($0) }
    }

    var lists: [FindingList] { [junk, developer, largeFiles] }

    func list(of pane: Pane) -> FindingList? { lists.first { $0.scan.pane == pane } }

    // MARK: Scanning

    /// One kind of scan after the other, because they all wait for the same disk.
    func scanEverything() {
        stopScanning()
        lists.forEach { $0.wait() }
        let choices = preferences.choices
        scanning = Task {
            async let appsLoaded: Void = apps.load(choices)
            await startup.load(choices)
            // After a cancel, a list that waits is waiting for the scan that came next.
            for list in lists where !Task.isCancelled && list.phase == .waiting { await list.run(on: engine, with: choices) }
            await appsLoaded
        }
    }

    func stopScanning() {
        scanning?.cancel()
        lists.forEach { $0.stop() }
        apps.stop()
    }

    func scan(_ list: FindingList) {
        let choices = preferences.choices
        Task { await list.run(on: engine, with: choices) }
    }

    func loadApps() { Task { await apps.load(preferences.choices) } }

    func loadStartup() { Task { await startup.load(preferences.choices) } }

    /// The Trash, and the permissions in System Settings, can change while the person is in another app.
    func becameActive() async {
        await trash.refresh()
        for list in lists where !list.isBusy {
            for folder in list.closed where await engine.canOpen(folder.url) {
                scan(list)
                break
            }
        }
    }

    // MARK: Cleaning

    /// Exactly what the button said: a scan could tick more before the work starts.
    func moveTicked(in list: FindingList) {
        guard !list.isBusy else { return }
        let ticked = list.tickedFindings
        Task { await move(ticked) }
    }

    func move(_ findings: [Finding]) async {
        guard pro.isPro || !findings.contains(where: \.category.needsPro) else { return isAskingForPro = true }
        do {
            await changed(try await trash.move(findings, preferences.choices, pro: pro.isPro))
        } catch {
            isAskingForPro = true
        }
    }

    func uninstallChosenApp() async {
        guard let app = apps.chosen?.finding else { return }
        let outcome = await trash.uninstall(app, leftovers: apps.tickedLeftovers, preferences.choices)
        apps.finishUninstall(outcome, preferences.choices)
        await changed(outcome)
    }

    func putBack() async {
        let outcome = await trash.putBack()
        lists.forEach { $0.bringBack(outcome.done.map(\.original)) }
        await changed(outcome)
    }

    func deleteForGood() async {
        _ = await trash.deleteForGood()
        await numbers.refreshHealth()
    }

    func setStartup(_ item: StartupItem, on: Bool) async {
        guard pro.isPro else { return isAskingForPro = true }
        do {
            try await startup.set(item, on: on, preferences.choices, pro: pro.isPro)
        } catch {
            isAskingForPro = true
        }
    }

    private func changed(_ outcome: Outcome) async {
        let categories = Set(outcome.done.map(\.category))
        let gone = outcome.done.filter { item in trash.items.contains(item) }.map(\.original)
        lists.forEach { $0.sendAway(gone) }
        if !categories.isDisjoint(with: [.app, .leftover]) { await apps.load(preferences.choices) }
        if !categories.isDisjoint(with: [.app, .leftover, .launchAgent]) { await startup.load(preferences.choices) }
        await numbers.refreshHealth()
    }

    // MARK: What to leave alone, and where to look

    func keep(_ app: AppRef) {
        guard !preferences.choices.keep.apps.contains(where: app.isSame) else { return }
        preferences.choices.keep.apps.append(app)
    }

    func keep(_ url: URL) {
        guard !preferences.choices.keep.folders.contains(url) else { return }
        preferences.choices.keep.folders.append(url)
    }

    private func respect(_ keep: KeepList) {
        lists.forEach { $0.respect(keep) }
        // The new value is not in place yet: Combine tells before it changes.
        Task {
            if !apps.entries.isEmpty { await apps.load(preferences.choices) }
            if startup.isLoaded { await startup.load(preferences.choices) }
        }
    }

    func addFolders(to list: FindingList) {
        let isProjects = list.scan == .developer
        let chosen = desktop.chooseFolders(isProjects ? "Choose the folder that holds your projects." : "Choose folders to look for large files in.")
        folderProblem = nil
        for folder in chosen {
            if let problem = ChosenFolder.problem(with: folder, for: isProjects ? .nodeModules : .largeFile, in: places) {
                folderProblem = problem
            } else if isProjects, !preferences.choices.projectFolders.contains(folder) {
                preferences.choices.projectFolders.append(folder)
            } else if !isProjects, !preferences.choices.largeFileFolders.contains(folder) {
                preferences.choices.largeFileFolders.append(folder)
            }
        }
        if !chosen.isEmpty { scan(list) }
    }

    func removeFolder(_ folder: URL, from list: FindingList) {
        preferences.choices.projectFolders.removeAll { list.scan == .developer && $0 == folder }
        preferences.choices.largeFileFolders.removeAll { list.scan == .largeFiles && $0 == folder }
        scan(list)
    }

    // MARK: Looking at one item

    func showInFinder(_ url: URL) {
        if desktop.canShow(url) { desktop.showInFinder(url) }
    }

    func preview(_ url: URL) {
        if desktop.canShow(url) { previewed = url }
    }
}
