import Foundation

/// The apps and folders a person never wants touched.
struct KeepList: Equatable, Sendable {
    var apps: [AppRef] = []
    var folders: [URL] = []

    func app(among owners: [AppRef]) -> AppRef? {
        apps.first { kept in owners.contains(where: kept.isSame) }
    }

    /// A kept folder that is this item, holds it, or is inside it.
    func folder(touching path: String) -> URL? {
        folders.first { folder in
            Paths.overlap(folder.path, path) || Paths.resolved(folder.path).map { Paths.overlap($0, path) } == true
        }
    }
}

/// What the person has set: what to leave alone, and where to look.
struct Choices: Equatable, Sendable {
    var keep = KeepList()
    var projectFolders: [URL] = []
    var largeFileFolders: [URL] = []
}
