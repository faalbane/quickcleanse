import Foundation

/// Finds what Xcode and package managers can make or fetch again.
struct DeveloperScanner {
    private static let minimum: Int64 = 1_000_000
    private static let archiveDays = 90.0

    let places: Places
    let rules: SafetyRules
    let now: Date
    let unavailableSimulators: @Sendable () -> [Simulator]

    func scan(_ report: (ScanEvent) -> Void) {
        let appraiser = Appraiser(rules: rules)
        report(.looking("Xcode builds"))
        builds(appraiser, report)
        archives(appraiser, report)
        deviceSupport(appraiser, report)
        report(.looking("simulators"))
        simulators(appraiser, report)
        report(.looking("package managers"))
        toolCaches(appraiser, report)
        report(.looking("projects"))
        ProjectScanner(rules: rules, now: now).scan(report)
    }

    private func builds(_ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        for url in Folder.contents(of: places.inLibrary("Developer/Xcode/DerivedData"), report) {
            guard var finding = appraiser.finding(at: url, .derivedData, name: Self.project(url.lastPathComponent), owners: [.xcode]) else { continue }
            finding.explain("Xcode makes this again the next time you build.", now: now, restDays: 7)
            report(.found(finding))
        }
    }

    private func archives(_ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        for day in Folder.contents(of: places.inLibrary("Developer/Xcode/Archives"), report) {
            for url in Folder.contents(of: day, report) {
                guard var finding = appraiser.finding(at: url, .archive, name: url.deletingPathExtension().lastPathComponent, owners: [.xcode]),
                      let made = finding.lastUsed, now.timeIntervalSince(made) >= Self.archiveDays * .day
                else { continue }
                finding.isTicked = false
                finding.why = "Keep it if you shipped this version: it makes crash reports readable."
                report(.found(finding))
            }
        }
    }

    private func deviceSupport(_ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        for folder in Territory.deviceSupportFolders {
            let system = folder.split(separator: "/").last?.split(separator: " ").first ?? ""
            let versions = Folder.contents(of: places.inLibrary(folder), report).map { (url: $0, version: SystemVersion($0.lastPathComponent)) }
            let newest = versions.map { $0.version.number }.max { $0.compare($1, options: .numeric) == .orderedAscending }
            for (url, version) in versions {
                guard var finding = appraiser.finding(at: url, .deviceSupport, name: "\(system) \(version.title)", owners: [.xcode]) else { continue }
                finding.explain("Xcode copies this again when you connect a device with this version.", now: now, restDays: 0)
                if finding.isTicked, version.number == newest {
                    finding.isTicked = false
                    finding.why = "Your newest \(system) version, so it is not ticked."
                }
                report(.found(finding))
            }
        }
    }

    private func simulators(_ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        let devices = places.inLibrary("Developer/CoreSimulator/Devices")
        guard !Folder.contents(of: devices, report).isEmpty else { return }
        for simulator in unavailableSimulators() where UUID(uuidString: simulator.udid) != nil {
            guard var finding = appraiser.finding(at: devices.appendingPathComponent(simulator.udid), .simulator, name: simulator.name) else { continue }
            finding.why = "The system version it needs is no longer installed, so it cannot start."
            report(.found(finding))
        }
    }

    private func toolCaches(_ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        for cache in ToolCache.all {
            guard var finding = appraiser.finding(at: places.home.appendingPathComponent(cache.path), .toolCache, name: cache.name), finding.bytes >= Self.minimum else { continue }
            finding.explain("Fetched or built again when a project needs it.", now: now, restDays: 1)
            report(.found(finding))
        }
    }

    /// "Compass-abcdefghijklmnopqrstuvwxyzab" is about Compass. "ModuleCache.noindex" is shared.
    private static func project(_ folder: String) -> String {
        if folder.hasSuffix(".noindex") { return "\(folder.dropLast(".noindex".count)) (all projects)" }
        return folder.replacingOccurrences(of: #"-[a-z]{28}$"#, with: "", options: .regularExpression)
    }
}

/// The name of a device support folder: "17.0 (21A328)", or "iPhone15,2 18.1 (22B83)" in newer versions of Xcode.
private struct SystemVersion {
    let number: String
    let title: String

    init(_ folder: String) {
        let parts = folder.split(separator: " ").map(String.init)
        let start = parts.firstIndex { $0.first?.isNumber == true } ?? 0
        number = parts.isEmpty ? "" : parts[start]
        let version = parts[start...].joined(separator: " ")
        title = start == 0 ? version : "\(version), \(parts[..<start].joined(separator: " "))"
    }
}
