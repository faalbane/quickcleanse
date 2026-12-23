import Foundation

/// The folders the engine works in. Tests pass made-up ones.
struct Places: Sendable {
    let home: URL
    let applications: [URL]
    let sharedLibrary: URL
    /// Where other disks appear.
    let volumes: URL

    static let thisMac: Places = {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return Places(
            home: home,
            applications: [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")],
            sharedLibrary: URL(fileURLWithPath: "/Library"),
            volumes: URL(fileURLWithPath: "/Volumes")
        )
    }()

    var library: URL { home.appendingPathComponent("Library") }

    func inLibrary(_ path: String) -> URL { library.appendingPathComponent(path) }
}
