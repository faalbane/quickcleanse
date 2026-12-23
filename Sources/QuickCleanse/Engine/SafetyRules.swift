import Foundation

/// Decides whether an item may go to the Trash, from what is on the disk at that moment. A scan asks
/// before it shows an item. `Remover` asks again right before it moves one.
struct SafetyRules: Sendable {
    /// What only the person can make again. Nothing comes out of these but a large file they picked themselves.
    static let personalFolders: [(path: String, name: String)] = [
        ("Documents", "Documents"), ("Desktop", "Desktop"), ("Pictures", "Pictures"), ("Music", "Music"), ("Movies", "Movies"),
        ("Library/Mail", "Mail"), ("Library/Messages", "Messages"), ("Library/Keychains", "Keychains"),
        ("Library/Mobile Documents", "iCloud Drive"), ("Library/CloudStorage", "a cloud folder"),
    ]

    let places: Places
    let choices: Choices
    let openApps: any OpenApps

    func check(_ finding: Finding) throws(Refusal) {
        let facts: FileFacts
        do { facts = try FileFacts(at: finding.url) } catch { throw Refusal(error) }
        try check(finding, facts)
    }

    /// The same decision about facts that a test makes up, such as another disk.
    func check(_ finding: Finding, _ facts: FileFacts) throws(Refusal) {
        guard facts.identity.kind != .link else { throw .link }
        guard facts.identity == finding.identity else { throw .replaced }
        guard !facts.isLocked else { throw .locked }
        guard let territory = Territory(places: places, choices: choices) else { throw .outside }
        let caches = "\(territory.home)/Library/Caches"
        // The folders around an item deeper in Caches say whose it is, too.
        try checkOwners(of: finding, names: Paths.parts(facts.realPath).suffix(Paths.depth(of: facts.realPath, below: caches) ?? 1).map(String.init))

        guard let root = territory.root(for: finding, at: facts) else { throw .outside }
        let isFromAnyDisk = finding.category == .largeFile || finding.category == .app
        guard let expected = try? FileFacts(at: URL(fileURLWithPath: isFromAnyDisk ? root : territory.home)), expected.disk == facts.disk
        else { throw .otherDisk }

        if finding.category != .largeFile,
           let personal = Self.personalFolders.first(where: { Paths.overlap("\(territory.home)/\($0.path)", facts.realPath) }) {
            throw .personal(personal.name)
        }
        if let kept = choices.keep.folder(touching: facts.realPath) { throw .kept(kept.lastPathComponent) }
        if finding.category == .toolCache || root == caches {
            if let precious = Precious.name(in: URL(fileURLWithPath: facts.realPath)) { throw .holds(precious) }
            // A search that was cut short proves nothing.
            guard !Task.isCancelled else { throw .stopped }
        }
        // The last one, because it is the only reason that goes away by itself: a scan still shows the item.
        try checkNotOpen(finding)
    }

    private func checkOwners(of finding: Finding, names: [String]) throws(Refusal) {
        if finding.owners.contains(where: { $0.bundleID.lowercased() == BundleID.quickCleanse }) { throw .itself }
        var owners = finding.owners
        switch finding.category {
        case .cache, .log, .app, .leftover, .launchAgent:
            if (names + owners.map(\.bundleID)).contains(where: BundleID.isApple) { throw .apple }
            // A kept app may be somewhere no scan looks, so that nobody else knows these files are its own.
            owners += names.flatMap(OwnerIndex(apps: choices.keep.apps).owners)
        default: break
        }
        if let kept = choices.keep.app(among: owners) { throw .kept(kept.name) }
    }

    private func checkNotOpen(_ finding: Finding) throws(Refusal) {
        let mayGoWhileOpen = switch finding.category {
        case .cache, .log: finding.isInUse
        case .launchAgent: true
        default: false
        }
        guard !mayGoWhileOpen, !finding.owners.isEmpty else { return }
        let open = openApps.list()
        if let owner = finding.owners.first(where: { owner in open.contains(where: owner.isSame) }) { throw .open(owner.name) }
        // An app that runs from any folder can have an ID that fits this name better: "com.example.app.beta".
        if finding.category == .leftover,
           let better = OwnerIndex(apps: finding.owners + open).owner(byIDOf: finding.url.lastPathComponent), !finding.owners.contains(where: better.isSame) {
            throw .open(better.name)
        }
    }
}

extension Refusal {
    init(_ problem: FileFacts.Problem) {
        switch problem {
        case .gone: self = .gone
        case .notAllowed: self = .notAllowed(.fullDiskAccess)
        case .failed(let code): self = .failed(String(cString: strerror(code)))
        }
    }
}
