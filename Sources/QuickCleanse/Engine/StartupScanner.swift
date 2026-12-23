import Foundation

/// A program that macOS starts by itself.
struct StartupItem: Identifiable, Hashable, Sendable {
    enum Place: CaseIterable, Sendable {
        /// Only for this person. The other two are for everyone on this Mac, and only shown.
        case person, everyone, service
    }

    let url: URL
    let place: Place
    let label: String
    /// The app it starts, or its label.
    let name: String
    let program: String?
    let isProgramMissing: Bool
    let isOn: Bool
    let owners: [AppRef]
    let canSwitch: Bool
    /// What removing it would move to the Trash. Nil when it cannot be removed.
    let finding: Finding?

    var id: URL { url }
}

struct StartupScanner {
    let places: Places
    let rules: SafetyRules
    let agents: any LaunchControl

    func items() -> [StartupItem] {
        let appraiser = Appraiser(rules: rules)
        let apps = AppCatalog.apps(in: places.applications)
        let overrides = (try? agents.overrides()) ?? [:]
        let folders: [(URL, StartupItem.Place)] = [
            (places.inLibrary("LaunchAgents"), .person),
            (places.sharedLibrary.appendingPathComponent("LaunchAgents"), .everyone),
            (places.sharedLibrary.appendingPathComponent("LaunchDaemons"), .service),
        ]
        return folders.flatMap { folder, place in
            Folder.contents(of: folder) { _ in }
                .filter { $0.pathExtension == "plist" }
                .compactMap { url in StartupFile(at: url).map { item(url, $0, place, apps, overrides, appraiser) } }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    private func item(_ url: URL, _ file: StartupFile, _ place: StartupItem.Place, _ apps: [InstalledApp], _ overrides: [String: Bool], _ appraiser: Appraiser) -> StartupItem {
        let owners = apps.filter { app in
            BundleID.owns(app.ref.bundleID, itemNamed: file.label) || file.program.map { Paths.depth(of: $0, below: app.url.path) != nil } == true
        }.map(\.ref)
        let name = file.program.flatMap(Self.appName) ?? file.label
        let isKept = rules.choices.keep.app(among: owners) != nil
        let isMine = place == .person && !isKept
        return StartupItem(
            url: url, place: place, label: file.label, name: name, program: file.program,
            isProgramMissing: file.program.map(isMissing) ?? false,
            isOn: overrides[file.label] ?? !file.isDisabled,
            owners: owners,
            canSwitch: isMine && StartupSwitch.isSafe(file.label),
            finding: isMine ? appraiser.finding(at: url, .launchAgent, name: name, owners: owners) : nil
        )
    }

    /// The outermost app in a path: helpers are often apps inside apps.
    private static func appName(_ program: String) -> String? {
        Paths.parts(program).first { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) }
    }

    private func isMissing(_ program: String) -> Bool {
        guard access(program, F_OK) != 0, errno == ENOENT || errno == ENOTDIR else { return false }
        // On a disk that is not connected right now, the program may well be there.
        guard Paths.depth(of: program, below: places.volumes.path) != nil else { return true }
        let disk = Paths.parts(program)[Paths.parts(places.volumes.path).count]
        return access(places.volumes.appendingPathComponent(String(disk)).path, F_OK) == 0
    }
}
