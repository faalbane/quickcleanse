import Foundation
@testable import QuickCleanse

/// A Mac made of a few files in a temporary folder. It is deleted when the test is over.
final class MadeUpMac: Sendable {
    let root: URL
    let places: Places
    let trash: FolderTrash
    let agents = RecordingAgents()

    init() throws {
        let temporary = Paths.resolved(FileManager.default.temporaryDirectory.path)!
        root = URL(fileURLWithPath: temporary).appendingPathComponent("QuickCleanse-\(UUID().uuidString)")
        // The home folder is reached through a symbolic link, as it is on a Mac that keeps it on another disk.
        let home = root.appendingPathComponent("home")
        try FileManager.default.createDirectory(at: root.appendingPathComponent("disk/home"), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: home, withDestinationURL: root.appendingPathComponent("disk/home"))
        places = Places(
            home: home,
            applications: [root.appendingPathComponent("Applications"), home.appendingPathComponent("Applications")],
            sharedLibrary: root.appendingPathComponent("SharedLibrary"),
            volumes: root.appendingPathComponent("Volumes")
        )
        trash = FolderTrash(folder: home.appendingPathComponent(".Trash"))
        for folder in [places.library] + places.applications { try make(folder) }
    }

    deinit { try? FileManager.default.removeItem(at: root) }

    var home: URL { places.home }

    /// Paths are inside the home folder.
    func at(_ path: String) -> URL { home.appendingPathComponent(path) }

    @discardableResult
    func folder(_ path: String) throws -> URL {
        try make(at(path))
        return at(path)
    }

    @discardableResult
    func file(_ path: String, bytes: Int = 10_000, daysOld: Double = 90) throws -> URL {
        try write(at(path), Data(repeating: 7, count: bytes), daysOld: daysOld)
        return at(path)
    }

    @discardableResult
    func link(_ path: String, to target: URL) throws -> URL {
        try make(at(path).deletingLastPathComponent())
        try FileManager.default.createSymbolicLink(at: at(path), withDestinationURL: target)
        return at(path)
    }

    @discardableResult
    func app(_ name: String, id: String, in folder: URL? = nil, daysOld: Double = 90) throws -> URL {
        let url = (folder ?? places.applications[0]).appendingPathComponent("\(name).app")
        let info = try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleIdentifier": id, "CFBundleShortVersionString": "2.1"], format: .xml, options: 0)
        try write(url.appendingPathComponent("Contents/Info.plist"), info, daysOld: daysOld)
        try write(url.appendingPathComponent("Contents/MacOS/\(name)"), Data(count: 20_000), daysOld: daysOld)
        return url
    }

    @discardableResult
    func launchAgent(_ label: String, program: String, in folder: URL? = nil) throws -> URL {
        let url = (folder ?? places.inLibrary("LaunchAgents")).appendingPathComponent("\(label).plist")
        let info = try PropertyListSerialization.data(
            fromPropertyList: ["Label": label, "ProgramArguments": [program, "--quiet"], "RunAtLoad": true], format: .xml, options: 0)
        try write(url, info, daysOld: 90)
        return url
    }

    func write(_ url: URL, _ data: Data, daysOld: Double) throws {
        try make(url.deletingLastPathComponent())
        try data.write(to: url)
        try setAge(url, daysOld: daysOld)
    }

    func setAge(_ url: URL, daysOld: Double) throws {
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -daysOld * 86_400)], ofItemAtPath: url.path)
    }

    /// What a scan would have found there.
    func finding(_ url: URL, _ category: QuickCleanse.Category, owners: [AppRef] = [], isInUse: Bool = false) throws -> Finding {
        let usage = DiskUsage().measure(url)
        return Finding(url: url, category: category, name: url.lastPathComponent, bytes: usage.bytes,
                       owners: owners, isInUse: isInUse, identity: try FileFacts(at: url).identity, contents: usage.contents)
    }

    func rules(_ choices: Choices = Choices(), open: [AppRef] = []) -> SafetyRules {
        SafetyRules(places: places, choices: choices, openApps: FixedApps(apps: open))
    }

    func remover(_ choices: Choices = Choices(), open: [AppRef] = [], files: (any FileMover)? = nil) -> Remover {
        Remover(rules: rules(choices, open: open), files: files ?? trash, agents: agents)
    }

    func exists(_ url: URL) -> Bool {
        var status = stat()
        return lstat(url.path, &status) == 0
    }

    private func make(_ folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
}

/// A Trash that is a plain folder.
struct FolderTrash: FileMover {
    let folder: URL

    func trash(_ url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let taken = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        let name = url.lastPathComponent
        let place = folder.appendingPathComponent(taken.contains(name) ? "\(taken.count) \(name)" : name)
        try FileManager.default.moveItem(at: url, to: place)
        return place
    }

    func move(_ url: URL, to destination: URL) throws { try SystemTrash().move(url, to: destination) }
    func erase(_ url: URL) throws { try SystemTrash().erase(url) }
}

/// Does something to an item just before it is moved, as another program could.
struct MeddlingTrash: FileMover {
    let trash: FolderTrash
    let meddle: @Sendable (URL) throws -> Void

    func trash(_ url: URL) throws -> URL {
        try meddle(url)
        return try trash.trash(url)
    }

    func move(_ url: URL, to destination: URL) throws { try trash.move(url, to: destination) }
    func erase(_ url: URL) throws { try trash.erase(url) }
}

/// Refuses everything with one error.
struct LockedTrash: FileMover {
    let code: CocoaError.Code

    func trash(_ url: URL) throws -> URL { throw CocoaError(code) }
    func move(_ url: URL, to destination: URL) throws { throw CocoaError(code) }
    func erase(_ url: URL) throws { throw CocoaError(code) }
}

struct FixedApps: OpenApps {
    let apps: [AppRef]
    func list() -> [AppRef] { apps }
    func programs() -> [RunningProgram] { [] }
    func quit(_ program: RunningProgram) {}
}

/// Programs that run without a window. Some do not quit when they are asked to.
final class HiddenPrograms: OpenApps, @unchecked Sendable {
    private let lock = NSLock()
    private let isStubborn: Bool
    private var running: [RunningProgram]

    init(_ paths: [String], isStubborn: Bool = false) {
        running = paths.enumerated().map { RunningProgram(id: Int32($0 + 1), path: $1) }
        self.isStubborn = isStubborn
    }

    func list() -> [AppRef] { [] }
    func programs() -> [RunningProgram] { lock.withLock { running } }
    func quit(_ program: RunningProgram) { lock.withLock { if !isStubborn { running.removeAll { $0 == program } } } }
}

/// Compass, opened after the first look.
final class LateApps: OpenApps, @unchecked Sendable {
    private let lock = NSLock()
    private var looks = 0

    func list() -> [AppRef] {
        lock.withLock {
            looks += 1
            return looks > 1 ? [.compass] : []
        }
    }

    func programs() -> [RunningProgram] { [] }
    func quit(_ program: RunningProgram) {}
}

/// Remembers what launchctl would have been asked.
final class RecordingAgents: LaunchControl, @unchecked Sendable {
    private let lock = NSLock()
    private var log: [String] = []
    private var switches: [String: Bool] = [:]

    var calls: [String] { lock.withLock { log } }

    func overrides() -> [String: Bool] { lock.withLock { switches } }
    func start(_ plist: URL) { lock.withLock { log.append("start \(plist.lastPathComponent)") } }
    func stop(label: String) { lock.withLock { log.append("stop \(label)") } }

    func setEnabled(_ enabled: Bool, label: String) {
        lock.withLock {
            log.append("\(enabled ? "enable" : "disable") \(label)")
            switches[label] = enabled
        }
    }
}

extension AppRef {
    static let compass = AppRef(bundleID: "com.example.compass", name: "Compass")
}
