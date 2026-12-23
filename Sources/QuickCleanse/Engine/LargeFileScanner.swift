import Foundation

/// Finds large files in the folders the person chose.
struct LargeFileScanner {
    static let defaultMinimum: Int64 = 100_000_000

    let rules: SafetyRules
    var minimum = defaultMinimum
    /// When the person last opened a file. Finder shows the same date.
    let lastOpened: @Sendable (URL) -> Date?

    func scan(_ report: (ScanEvent) -> Void) {
        guard let territory = Territory(places: rules.places, choices: rules.choices) else { return }
        let appraiser = Appraiser(rules: rules)
        let library = "\(territory.home)/Library"
        for folder in ChosenFolder.withoutNested(rules.choices.largeFileFolders) {
            guard (try? FileFacts(at: folder)) != nil else {
                report(.missing(folder))
                continue
            }
            report(.looking(folder.lastPathComponent))
            let walk = FileWalk(URL(fileURLWithPath: territory.real(folder))) { item in
                if item.depth > 0, item.isHidden { return .skipFolder }
                if item.kind == .folder {
                    let path = item.path
                    if path == library { return .skipFolder }
                    if item.depth == 1 { report(.looking("\(folder.lastPathComponent)/\(item.name)")) }
                    guard item.depth > 0, Package.isPackage(URL(fileURLWithPath: path)) else { return .goOn }
                    examine(path, territory, appraiser, report)
                    return .skipFolder
                }
                if item.kind == .file, item.status.bytesOnDisk >= minimum { examine(item.path, territory, appraiser, report) }
                return .goOn
            }
            walk.closedFolders.forEach { report(.closed(ClosedFolder(url: $0, page: .filesAndFolders))) }
        }
    }

    private func examine(_ path: String, _ territory: Territory, _ appraiser: Appraiser, _ report: (ScanEvent) -> Void) {
        let url = URL(fileURLWithPath: path)
        guard var finding = appraiser.finding(at: url, .largeFile, name: url.lastPathComponent), finding.bytes >= minimum else { return }
        finding.lastUsed = lastOpened(url)
        finding.isTicked = false
        if territory.isInCloudFolder(path) || (try? url.resourceValues(forKeys: [.isUbiquitousItemKey]))?.isUbiquitousItem == true {
            finding.why = "In a cloud folder. Removing it here removes it from your other devices too."
        }
        report(.found(finding))
    }
}
