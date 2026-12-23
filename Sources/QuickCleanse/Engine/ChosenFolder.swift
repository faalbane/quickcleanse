import Foundation

/// The folders a person adds to look in.
enum ChosenFolder {
    /// Why this folder cannot be added, in a sentence for the person. Nil when it can.
    static func problem(with folder: URL, for category: Category, in places: Places) -> String? {
        guard let territory = Territory(places: places, choices: Choices()) else { return "Your home folder could not be read." }
        let path = Paths.resolved(folder.path) ?? territory.real(folder)
        if category == .largeFile {
            guard territory.mayHoldLargeFiles(path) else { return "Choose a folder in your home folder, or on another disk." }
            guard !territory.isInLibrary(path) || territory.isInCloudFolder(path), path != "\(territory.home)/Library" else {
                return "What is in Library belongs to your apps. Choose another folder."
            }
            return nil
        }
        guard territory.isHome(orInside: path) else { return "Choose a folder in your home folder." }
        if let folder = closedToProjects(in: territory).first(where: { path == $0 || Paths.depth(of: path, below: $0) != nil }) {
            return "QuickCleanse never cleans inside \(URL(fileURLWithPath: folder).lastPathComponent). Choose another folder."
        }
        return nil
    }

    /// Folders in which projects are left alone, so there is no reason to look there either.
    static func closedToProjects(in territory: Territory) -> Set<String> {
        Set((["Library"] + SafetyRules.personalFolders.map { $0.path }).map { "\(territory.home)/\($0)" })
    }

    /// Leaves out folders that are inside another one in the list.
    static func withoutNested(_ folders: [URL]) -> [URL] {
        var seen: Set<String> = []
        return folders.filter { folder in
            seen.insert(folder.path).inserted && !folders.contains { Paths.depth(of: folder.path, below: $0.path) != nil }
        }
    }
}
