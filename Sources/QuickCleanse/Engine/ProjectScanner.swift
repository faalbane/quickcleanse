import Foundation

/// Finds `node_modules` in projects that nobody has touched for a while.
struct ProjectScanner {
    private static let days = 60.0

    let rules: SafetyRules
    let now: Date

    func scan(_ report: (ScanEvent) -> Void) {
        guard let territory = Territory(places: rules.places, choices: rules.choices) else { return }
        let appraiser = Appraiser(rules: rules)
        var lastTouched: [URL: Date] = [:]
        for chosen in ChosenFolder.withoutNested(rules.choices.projectFolders) {
            guard (try? FileFacts(at: chosen)) != nil else {
                report(.missing(chosen))
                continue
            }
            let folder = URL(fileURLWithPath: territory.real(chosen))
            for project in projects(in: folder, except: ChosenFolder.closedToProjects(in: territory)) {
                let root = outermostProject(around: project, in: folder)
                let touched = lastTouched[root] ?? newestFile(in: root)
                lastTouched[root] = touched
                guard !Task.isCancelled, now.timeIntervalSince(touched) >= Self.days * .day,
                      var finding = appraiser.finding(at: project.appendingPathComponent("node_modules"), .nodeModules, name: Self.name(of: project, in: root))
                else { continue }
                finding.lastUsed = touched
                finding.why = "Your package manager fetches these again when you go back to the project."
                report(.found(finding))
            }
        }
    }

    /// Folders with a `node_modules` that the `package.json` next to it can bring back.
    private func projects(in folder: URL, except closed: Set<String>) -> [URL] {
        var found: [URL] = []
        _ = FileWalk(folder) { item in
            guard item.kind == .folder else { return .goOn }
            let url = URL(fileURLWithPath: item.path)
            // The modules inside an app are a part of it, and no package manager brings them back.
            guard item.depth == 0 || !item.isHidden && !closed.contains(item.path) && !Package.isPackage(url) else { return .skipFolder }
            guard item.isNamed("node_modules") else { return .goOn }
            let project = url.deletingLastPathComponent()
            if Self.exists("package.json", in: project) { found.append(project) }
            return .skipFolder
        }
        return found
    }

    /// A package inside a larger project is in use as long as that project is.
    private func outermostProject(around project: URL, in folder: URL) -> URL {
        let levels = Paths.depth(of: project.path, below: folder.path) ?? 0
        let around = Array(sequence(first: project) { $0.deletingLastPathComponent() }.prefix(levels + 1))
        return around.last { Self.exists(".git", in: $0) || Self.exists("package.json", in: $0) } ?? project
    }

    private func newestFile(in project: URL) -> Date {
        var newest = Date.distantPast
        _ = FileWalk(project) { item in
            if item.isNamed("node_modules") { return .skipFolder }
            if item.kind == .file { newest = max(newest, item.status.st_mtimespec.date) }
            // One recent file settles it.
            return now.timeIntervalSince(newest) < Self.days * .day ? .stop : .goOn
        }
        return newest
    }

    private static func name(of project: URL, in root: URL) -> String {
        let levels = Paths.depth(of: project.path, below: root.path) ?? 0
        return Paths.parts(project.path).suffix(levels + 1).joined(separator: "/")
    }

    private static func exists(_ name: String, in folder: URL) -> Bool {
        access(folder.appendingPathComponent(name).path, F_OK) == 0
    }
}
