import Foundation

/// Paths compared part by part, so that "/a/bc" is not taken to be inside "/a/b".
enum Paths {
    /// The path with every symbolic link in it followed, or nil when there is nothing there.
    static func resolved(_ path: String) -> String? {
        guard let real = realpath(path, nil) else { return nil }
        defer { free(real) }
        return String(cString: real)
    }

    /// How many levels `path` is below `folder`: 1 for something directly in it. Nil when it is not inside.
    static func depth(of path: String, below folder: String) -> Int? {
        let path = parts(path), folder = parts(folder)
        guard path.count > folder.count, path.starts(with: folder) else { return nil }
        return path.count - folder.count
    }

    /// Whether one is the other, or is inside it. Ignores case: where that is wrong, it protects too much.
    static func overlap(_ one: String, _ other: String) -> Bool {
        let one = parts(one.lowercased()), other = parts(other.lowercased())
        return one.starts(with: other) || other.starts(with: one)
    }

    static func parts(_ path: String) -> [Substring] {
        path.split(separator: "/")
    }
}
