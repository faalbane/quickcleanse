import Foundation

/// Folders that lie among the caches although no app makes them again: the local history of code editors
/// (JetBrains, Android Studio), which holds versions of a file that exist nowhere else, and the
/// environments that Poetry makes for projects.
enum Precious {
    /// How deep below Caches an item can be when the folders around it cannot go whole.
    static let deepestItem = 4

    private static let names: Set = ["localhistory", "virtualenvs"]
    /// Editors keep theirs in Caches/JetBrains/IntelliJIdea2025.3/LocalHistory.
    private static let levels = 3

    /// The name of such a folder: this one, or the first one at most three levels below it.
    static func name(in folder: URL) -> String? {
        var found: String?
        _ = FileWalk(folder) { item in
            guard item.kind != .file else { return .goOn }
            if names.contains(item.name.lowercased()) {
                found = item.name
                return .stop
            }
            return item.depth < levels ? .goOn : .skipFolder
        }
        return found
    }

    /// What can go one by one: the folders beside the precious ones, or just this folder when it holds none.
    static func parts(of folder: URL, levels: Int = deepestItem) -> [URL] {
        guard name(in: folder) != nil else { return [folder] }
        guard levels > 1, !names.contains(folder.lastPathComponent.lowercased()) else { return [] }
        return Folder.contents(of: folder) { _ in }.flatMap { parts(of: $0, levels: levels - 1) }
    }
}
