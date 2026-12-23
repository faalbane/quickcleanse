import Foundation

/// Finds caches, logs, old crash reports and old installers.
struct JunkScanner {
    /// Smaller ones only make the list longer.
    private static let minimum: Int64 = 1_000_000
    private static let crashReportDays = 7.0
    private static let installerDays = 30.0
    /// Apple's own caches that do not say so in their name.
    private static let appleCaches: Set = [
        "akd", "animoji", "askpermissiond", "cloudkit", "familycircle", "familycircled", "gamekit", "geoservices", "helpd", "passkit", "siritts", "temporaryitems",
    ]

    private static let companyFolder = "It is named after a company, not after one app, so it is not ticked."

    let places: Places
    let rules: SafetyRules
    let now: Date

    func scan(_ report: (ScanEvent) -> Void) {
        let appraiser = Appraiser(rules: rules)
        let installed = AppCatalog.apps(in: places.applications).map(\.ref)
        let elsewhere = appraiser.openApps.filter { open in !installed.contains(where: open.isSame) }
        let index = OwnerIndex(apps: installed + elsewhere)
        report(.looking("caches"))
        caches(appraiser, index, report)
        report(.looking("logs"))
        logs(appraiser, index, report)
        report(.looking("crash reports"))
        crashReports(appraiser, report)
        report(.looking("old installers"))
        installers(appraiser, report)
    }

    private func caches(_ appraiser: Appraiser, _ index: OwnerIndex, _ report: (ScanEvent) -> Void) {
        let forDevelopers = Set(ToolCache.all.map { places.home.appendingPathComponent($0.path).path })
        for url in Folder.contents(of: places.inLibrary("Caches"), report) {
            let folder = url.lastPathComponent
            guard !BundleID.isApple(folder), !Self.appleCaches.contains(folder.lowercased()), !forDevelopers.contains(url.path) else { continue }
            let owners = index.owners(ofItemNamed: folder)
            for part in Precious.parts(of: url) {
                let deeper = Paths.parts(part.path).dropFirst(Paths.parts(url.path).count).map(String.init)
                let title = ([name(of: folder, owners)] + deeper).joined(separator: "/")
                guard var finding = appraiser.finding(at: part, .cache, name: title, owners: owners), finding.bytes >= Self.minimum else { continue }
                if index.isNamedAfterCompany(folder) {
                    finding.isTicked = false
                    finding.why = Self.companyFolder
                } else if let owner = owners.first {
                    finding.explain("\(owner.name) makes these files again when it needs them.", now: now, restDays: 1)
                } else if BundleID.looksLikeOne(folder) {
                    finding.explain("The app that made these files is not in your Applications folder.", now: now, restDays: 1)
                } else {
                    finding.isTicked = false
                    finding.why = "No app in your Applications folder goes by this name, so it is not ticked."
                }
                report(.found(finding))
            }
        }
    }

    private func logs(_ appraiser: Appraiser, _ index: OwnerIndex, _ report: (ScanEvent) -> Void) {
        for url in Folder.contents(of: places.inLibrary("Logs"), report) {
            let owners = index.owners(ofItemNamed: url.lastPathComponent)
            guard var finding = appraiser.finding(at: url, .log, name: name(of: url.lastPathComponent, owners), owners: owners), finding.bytes >= Self.minimum else { continue }
            finding.explain("Only useful to find out what went wrong. New ones are made as needed.", now: now, restDays: 1)
            if index.isNamedAfterCompany(url.lastPathComponent) {
                finding.isTicked = false
                finding.why = Self.companyFolder
            }
            report(.found(finding))
        }
    }

    private func crashReports(_ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        let folder = places.inLibrary("Logs/DiagnosticReports")
        for url in Folder.contents(of: folder, report) + Folder.contents(of: folder.appendingPathComponent("Retired"), report) {
            guard ["ips", "crash", "hang", "spin", "diag"].contains(url.pathExtension),
                  var finding = appraiser.finding(at: url, .crashReport, name: Self.crashedApp(url.lastPathComponent)),
                  let written = finding.lastUsed, now.timeIntervalSince(written) >= Self.crashReportDays * .day
            else { continue }
            finding.why = "macOS wrote this when \(finding.name) had a problem. Nothing needs it."
            report(.found(finding))
        }
    }

    private func installers(_ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        for url in Folder.contents(of: places.home.appendingPathComponent("Downloads"), page: .filesAndFolders, report) where Territory.isInstaller(url.lastPathComponent) {
            guard let arrived = Self.arrival(of: url), now.timeIntervalSince(arrived) >= Self.installerDays * .day,
                  var finding = appraiser.finding(at: url, .installer, name: url.lastPathComponent)
            else { continue }
            finding.lastUsed = arrived
            finding.isTicked = false
            finding.why = "You only need it to install the app again."
            report(.found(finding))
        }
    }

    /// A download can carry a date from long before it was downloaded, so the newest of them counts.
    private static func arrival(of url: URL) -> Date? {
        let dates = try? url.resourceValues(forKeys: [.addedToDirectoryDateKey, .creationDateKey, .contentModificationDateKey])
        return [dates?.addedToDirectoryDate, dates?.creationDate, dates?.contentModificationDate].compactMap { $0 }.max()
    }

    /// "Compass-2026-01-02-030405.ips" and "Compass_2026-01-02-030405_Mac.crash" are both about Compass.
    static func crashedApp(_ file: String) -> String {
        file.range(of: #"[-_]\d{4}-\d{2}-\d{2}-"#, options: .regularExpression).map { String(file[..<$0.lowerBound]) } ?? file
    }

    /// The app's name, and what follows its ID when there is more than one folder for it.
    private func name(of folder: String, _ owners: [AppRef]) -> String {
        guard owners.count == 1, let owner = owners.first, folder.lowercased() != owner.name.lowercased() else { return folder }
        guard BundleID.owns(owner.bundleID, itemNamed: folder) else { return folder }
        let rest = folder.dropFirst(owner.bundleID.count + 1)
        return rest.isEmpty ? owner.name : "\(owner.name) (\(rest))"
    }
}
