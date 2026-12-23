import Foundation

/// The installed apps, and what the chosen one keeps in the Library folder.
@MainActor
final class AppsModel: ObservableObject {
    enum Order: String, CaseIterable, Identifiable {
        case size = "By size", name = "By name", lastOpened = "By last opened"
        var id: Self { self }
    }

    @Published private(set) var entries: [AppEntry] = []
    @Published private(set) var isLoading = false
    @Published var order = Order.size
    @Published var search = ""

    @Published private(set) var chosen: AppEntry?
    /// Nil while they are being looked up.
    @Published private(set) var leftovers: [Finding]?
    @Published private(set) var ticked: Set<Finding.ID> = []
    @Published private(set) var state = AppState.closed

    private let engine: any Engine
    private var running: Task<Void, Never>?
    private var looking: Task<Void, Never>?

    init(engine: any Engine) { self.engine = engine }

    var shown: [AppEntry] {
        let found = search.isEmpty ? entries : entries.filter { $0.app.ref.name.localizedCaseInsensitiveContains(search) }
        switch order {
        case .size: return found.sorted { $0.bytes > $1.bytes }
        case .name: return found
        // Those macOS has no date for were opened long ago, or never.
        case .lastOpened: return found.sorted { ($0.lastOpened ?? .distantPast) < ($1.lastOpened ?? .distantPast) }
        }
    }

    var tickedLeftovers: [Finding] { (leftovers ?? []).filter { ticked.contains($0.id) } }

    /// The app is out of reach, or gone already. What it left can still go.
    var hasOnlyLeftovers: Bool { state == .gone || chosen?.refusal != nil }

    var canUninstall: Bool {
        guard leftovers != nil else { return false }
        switch state {
        case .open: return false
        case .closed: return !hasOnlyLeftovers
        case .gone: return !tickedLeftovers.isEmpty
        }
    }

    func load(_ choices: Choices) async {
        running?.cancel()
        let task = Task { await listen(to: engine.apps(choices), choices) }
        running = task
        await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    }

    func stop() {
        running?.cancel()
        isLoading = false
    }

    private func listen(to apps: AsyncStream<AppEntry>, _ choices: Choices) async {
        isLoading = true
        var found: [AppEntry] = []
        for await entry in apps {
            guard !Task.isCancelled else { break }
            found.append(entry)
            // The old list stays until there is a longer one, so that it does not flicker.
            if found.count > entries.count { entries = found }
        }
        // Another search has started, or somebody stopped this one.
        guard !Task.isCancelled else { return }
        entries = found
        isLoading = false
        guard let chosen else { return }
        let entry = entries.first { $0.id == chosen.id }
        if state != .gone {
            self.chosen = entry
        } else if let entry {
            // Somebody put it back.
            choose(entry, choices)
        }
    }

    // MARK: The chosen app

    func choose(_ entry: AppEntry?, _ choices: Choices) {
        looking?.cancel()
        (chosen, leftovers, ticked, state) = (entry, nil, [], .closed)
        guard let entry, entry.finding != nil else { return }
        looking = Task {
            let found = await engine.leftovers(of: entry.app, choices)
            guard !Task.isCancelled else { return }
            leftovers = found
            ticked = Set(found.filter(\.isTicked).map(\.id))
        }
    }

    /// Files that had to stay are out of reach once their app has left the list, so they stay on this page.
    func finishUninstall(_ outcome: Outcome, _ choices: Choices) {
        guard let app = chosen?.app, let before = leftovers, !outcome.done.isEmpty else { return }
        let settled = Set(outcome.done.map(\.original) + outcome.skipped.filter { $0.reason == .gone }.map(\.url))
        let left = before.filter { !settled.contains($0.url) }
        guard left.contains(where: { ticked.contains($0.id) }) else { return choose(nil, choices) }
        looking?.cancel()
        (leftovers, state) = (left, .gone)
        looking = Task {
            let found = await engine.leftovers(of: app, choices)
            guard !Task.isCancelled else { return }
            // Shared folders are known from the signature of the app, which is in the Trash now.
            leftovers = found + left.filter { old in !found.contains { $0.id == old.id } }
            let added = found.filter { new in new.isTicked && !left.contains { $0.id == new.id } }
            let unticked = found.filter { new in !new.isTicked && left.contains { $0.id == new.id && $0.isTicked } }
            ticked = ticked.intersection(left.map(\.id)).union(added.map(\.id)).subtracting(unticked.map(\.id))
        }
    }

    func setTicked(_ isTicked: Bool, _ findings: [Finding]) {
        if isTicked { ticked.formUnion(findings.map(\.id)) } else { ticked.subtract(findings.map(\.id)) }
    }

    /// Looks every second while the app is on screen, because it quits, and goes away in Finder, without a word.
    func watchChosen() async {
        guard let chosen, chosen.finding != nil else { return }
        while true {
            let now = await engine.state(of: chosen.app)
            if Task.isCancelled { return }
            if now != state { state = now }
            if now == .gone { return }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
    }
}
