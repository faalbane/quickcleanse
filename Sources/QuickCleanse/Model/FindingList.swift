import Foundation

/// The findings of one kind of scan, and which of them are ticked.
@MainActor
final class FindingList: ObservableObject {
    enum Phase { case new, waiting, scanning, stopped, done }

    struct Group: Identifiable {
        let category: Category
        var findings: [Finding]

        var id: Category { category }
        var bytes: Int64 { findings.reduce(0) { $0 + $1.bytes } }
    }

    let scan: Scan
    @Published private(set) var phase = Phase.new
    /// What the scan is looking at.
    @Published private(set) var place = ""
    /// The largest first in every group.
    @Published private(set) var groups: [Group] = []
    @Published private(set) var ticked: Set<Finding.ID> = []
    @Published private(set) var closed: [ClosedFolder] = []
    @Published private(set) var missing: [URL] = []

    /// Findings that are in the Trash, in case they are put back.
    private var away: [Finding] = []
    /// What the person decided to keep. No later scan ticks it again.
    private var spared: Set<Finding.ID> = []
    private var running: Task<Void, Never>?

    init(_ scan: Scan) { self.scan = scan }

    var findings: [Finding] { groups.flatMap(\.findings) }
    var tickedFindings: [Finding] { findings.filter { ticked.contains($0.id) } }
    var bytes: Int64 { groups.reduce(0) { $0 + $1.bytes } }
    var isBusy: Bool { phase == .waiting || phase == .scanning }

    // MARK: Scanning

    /// Shows that its turn will come.
    func wait() { phase = .waiting }

    /// Starts again from nothing. Returns when the scan is over or was stopped.
    func run(on engine: any Engine, with choices: Choices) async {
        running?.cancel()
        let task = Task { await listen(to: engine.findings(scan, choices)) }
        running = task
        await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
    }

    func stop() {
        running?.cancel()
        switch phase {
        case .scanning: phase = .stopped
        case .waiting: phase = groups.isEmpty ? .new : .done
        case .new, .stopped, .done: break
        }
    }

    private func listen(to events: AsyncStream<ScanEvent>) async {
        (phase, place, groups, ticked, closed, missing, away) = (.scanning, "", [], [], [], [], [])
        for await event in events {
            // A newer scan has taken over.
            guard !Task.isCancelled else { break }
            switch event {
            case .looking(let place): self.place = place
            case .found(let finding): add(finding, isTicked: finding.isTicked && !spared.contains(finding.id))
            case .closed(let folder): closed.append(folder)
            case .missing(let folder): missing.append(folder)
            }
        }
        if !Task.isCancelled { phase = .done }
    }

    // MARK: Ticking

    func isTicked(_ finding: Finding) -> Bool { ticked.contains(finding.id) }

    func setTicked(_ isTicked: Bool, _ findings: [Finding]) {
        let ids = findings.map(\.id)
        if isTicked {
            ticked.formUnion(ids)
            spared.subtract(ids)
        } else {
            ticked.subtract(ids)
            spared.formUnion(ids)
        }
    }

    // MARK: What happened to them

    func sendAway(_ urls: [URL]) {
        let urls = Set(urls)
        away += findings.filter { urls.contains($0.url) }
        drop { urls.contains($0.url) }
    }

    func bringBack(_ urls: [URL]) {
        let urls = Set(urls)
        for finding in away where urls.contains(finding.url) { add(finding, isTicked: false) }
        spared.formUnion(urls)
        away.removeAll { urls.contains($0.url) }
    }

    /// Leaves out what is on the keep list now.
    func respect(_ keep: KeepList) {
        drop { keep.app(among: $0.owners) != nil || keep.folder(touching: $0.url.path) != nil }
    }

    private func drop(_ isUnwanted: (Finding) -> Bool) {
        for index in groups.indices { groups[index].findings.removeAll(where: isUnwanted) }
        groups.removeAll(where: \.findings.isEmpty)
        ticked.formIntersection(findings.map(\.id))
    }

    private func add(_ finding: Finding, isTicked: Bool) {
        let order = Category.allCases
        if !groups.contains(where: { $0.category == finding.category }) {
            let place = groups.firstIndex { order.firstIndex(of: $0.category)! > order.firstIndex(of: finding.category)! }
            groups.insert(Group(category: finding.category, findings: []), at: place ?? groups.endIndex)
        }
        guard let group = groups.firstIndex(where: { $0.category == finding.category }) else { return }
        let index = groups[group].findings.firstIndex { $0.bytes < finding.bytes }
        groups[group].findings.insert(finding, at: index ?? groups[group].findings.endIndex)
        if isTicked { ticked.insert(finding.id) }
    }
}
