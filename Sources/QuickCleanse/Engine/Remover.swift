import Foundation

struct ProRequired: Error {}

/// The only part of QuickCleanse that changes files. It moves items to the Trash and, when asked, puts
/// them back or deletes them for good. Every item passes the safety rules first, whoever asks.
struct Remover: Sendable {
    let rules: SafetyRules
    let files: any FileMover
    let agents: any LaunchControl
    var itemDone: ItemReport = { _ in }
    /// How many seconds the helpers of an app get to quit.
    var patience: TimeInterval = 5
    /// A test cannot put another disk inside a folder, so it says that there is one.
    var measure: @Sendable (URL) -> DiskUsage.Measurement = { DiskUsage().measure($0) }

    func moveToTrash(_ findings: [Finding], pro: Bool) throws(ProRequired) -> Outcome {
        guard pro || !findings.contains(where: \.category.needsPro) else { throw ProRequired() }
        return moveAll(findings)
    }

    /// The app goes first. When it has to stay, so do its files: an app that lost its settings is worse
    /// off than one that was not uninstalled.
    func uninstall(_ app: Finding, leftovers: [Finding]) -> Outcome {
        var outcome = moveAll([app], startupFiles: leftovers.map(\.url))
        // The person moved it to the Trash in Finder, and not to another folder with apps.
        if outcome.skipped.first?.reason == .gone, !app.owners.contains(where: { AppCatalog.holds($0, in: rules.places.applications) }) {
            return moveAll(leftovers)
        }
        if !outcome.done.isEmpty {
            let rest = moveAll(leftovers)
            outcome.done += rest.done
            outcome.skipped += rest.skipped
        } else if !outcome.skipped.isEmpty {
            outcome.skipped += leftovers.map { Skipped(name: $0.name, url: $0.url, reason: .appStayed) }
        }
        return outcome
    }

    func putBack(_ items: [TrashedItem]) -> Outcome {
        each(items) { item throws(Refusal) in
            try checkInTrash(item)
            do { try files.move(item.trashed, to: item.original) } catch { throw Refusal(error, moving: item.trashed, item.category) }
        }
    }

    func deleteForGood(_ items: [TrashedItem]) -> Outcome {
        each(items) { item throws(Refusal) in
            try checkInTrash(item)
            do { try files.erase(item.trashed) } catch { throw Refusal(error, moving: item.trashed, item.category) }
        }
    }

    /// What the person has not taken out of the Trash or deleted in the meantime.
    func stillInTrash(_ items: [TrashedItem]) -> [TrashedItem] {
        items.filter { item in
            do throws(Refusal) { try checkInTrash(item) } catch { return error == .notAllowed(.fullDiskAccess) }
            return true
        }
    }

    // MARK: One item at a time

    private func moveAll(_ findings: [Finding], startupFiles: [URL] = []) -> Outcome {
        var outcome = Outcome()
        for finding in findings {
            do throws(Refusal) {
                let item = try move(finding, startupFiles)
                itemDone(item)
                outcome.done.append(item)
            } catch {
                guard error != .stopped else { break }
                outcome.skipped.append(Skipped(name: finding.name, url: finding.url, reason: error))
            }
        }
        return outcome
    }

    /// - Parameter startupFiles: those that start the helpers of the app that goes.
    private func move(_ finding: Finding, _ startupFiles: [URL]) throws(Refusal) -> TrashedItem {
        try rules.check(finding)
        let usage = measure(finding.url)
        guard !Task.isCancelled else { throw .stopped }
        guard !usage.holdsAnotherDisk else { throw .otherDisk }
        try checkUnchanged(finding, usage.contents)

        let hasHelpers = finding.category == .app && !helpers(in: finding.url).isEmpty
        let stopped = (hasHelpers ? startupFiles : [finding.url]).filter(stop)
        do throws(Refusal) {
            if hasHelpers { try quitHelpers(in: finding.url) }
            // All of this takes a while, so look once more.
            try rules.check(finding)
            let trashed: URL
            do { trashed = try files.trash(finding.url) } catch { throw Refusal(error, moving: finding.url, finding.category) }
            try undoIfSwapped(trashed, finding)
            return TrashedItem(name: finding.name, category: finding.category, bytes: finding.bytes, original: finding.url, trashed: trashed, identity: finding.identity)
        } catch {
            for file in stopped { try? agents.start(file) }
            throw error
        }
    }

    private func checkUnchanged(_ finding: Finding, _ contents: Contents) throws(Refusal) {
        if finding.category == .leftover {
            // An app writes to its files until it quits, so a change says nothing. New documents do.
            guard !finding.isTicked || !LeftoverFinder.holdsDocuments(finding.url) else { throw .newDocuments }
        } else {
            guard finding.isInUse || contents == finding.contents else { throw .changed }
        }
    }

    /// Stops what a startup file started. Its label can be anything, also that of a part of macOS.
    private func stop(_ file: URL) -> Bool {
        guard StartupFile.isAgent(file), let label = StartupFile(at: file)?.label, StartupSwitch.isSafe(label) else { return false }
        try? agents.stop(label: label)
        return true
    }

    /// A helper that went on would run from the Trash and make its folders in Library again. Many have no
    /// window, so the person could not quit them.
    private func quitHelpers(in app: URL) throws(Refusal) {
        helpers(in: app).forEach(rules.openApps.quit)
        let end = Date(timeIntervalSinceNow: patience)
        while let helper = helpers(in: app).first {
            guard !Task.isCancelled else { throw .stopped }
            guard Date() < end else { throw .helper(helper.name) }
            Thread.sleep(forTimeInterval: 0.1)
        }
    }

    /// Without its extensions: macOS starts and ends those itself.
    private func helpers(in app: URL) -> [RunningProgram] {
        guard let folder = Paths.resolved(app.path) else { return [] }
        return rules.openApps.programs().filter { program in
            guard let depth = Paths.depth(of: program.path, below: folder) else { return false }
            return !Paths.parts(program.path).suffix(depth).contains { $0.hasSuffix(".appex") || $0.hasSuffix(".xpc") }
        }
    }

    /// Between the last check and the move there is a moment in which another program could put something
    /// else in the item's place. What moved is then not what was checked, and goes back.
    private func undoIfSwapped(_ trashed: URL, _ finding: Finding) throws(Refusal) {
        guard let facts = try? FileFacts(at: trashed), facts.identity != finding.identity else { return }
        do { try files.move(trashed, to: finding.url) } catch { throw .strayed }
        throw .replaced
    }

    private func checkInTrash(_ item: TrashedItem) throws(Refusal) {
        let facts: FileFacts
        do { facts = try FileFacts(at: item.trashed) } catch { throw Refusal(error) }
        let folder = URL(fileURLWithPath: facts.realPath).deletingLastPathComponent()
        // Other disks keep one Trash for each person: .Trashes/501.
        guard folder.lastPathComponent == ".Trash" || folder.deletingLastPathComponent().lastPathComponent == ".Trashes" else { throw .outside }
        guard facts.identity == item.identity else { throw .replaced }
    }

    private func each(_ items: [TrashedItem], _ act: (TrashedItem) throws(Refusal) -> Void) -> Outcome {
        var outcome = Outcome()
        for item in items {
            if Task.isCancelled { break }
            do throws(Refusal) {
                try act(item)
                itemDone(item)
                outcome.done.append(item)
            } catch {
                outcome.skipped.append(Skipped(name: item.name, url: item.trashed, reason: error))
            }
        }
        return outcome
    }
}

private extension Refusal {
    init(_ error: any Error, moving url: URL, _ category: Category) {
        switch (error as? CocoaError)?.code {
        case .featureUnsupported: self = .noTrash
        case .fileNoSuchFile, .fileReadNoSuchFile: self = .gone
        case .fileWriteFileExists: self = .occupied
        case .fileWriteNoPermission, .fileReadNoPermission:
            // macOS gives one error for two cases: the item belongs to an administrator, or the person has
            // not given QuickCleanse access yet.
            if access(url.path, W_OK) != 0, errno == EACCES { self = .needsPassword } else {
                self = .notAllowed(category == .app ? .appManagement : .fullDiskAccess)
            }
        default: self = .failed(error.localizedDescription)
        }
    }
}
