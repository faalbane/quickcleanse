import Foundation

// Everything the engine does to the Mac, or asks it, goes through these. Tests bring their own, so they
// never reach the real Trash, launchctl or another process.

/// The three ways QuickCleanse changes files.
protocol FileMover: Sendable {
    /// Moves an item to the Trash and says where it is now.
    func trash(_ url: URL) throws -> URL
    /// Never replaces anything that is already there.
    func move(_ url: URL, to destination: URL) throws
    func erase(_ url: URL) throws
}

/// The part of macOS that starts background programs.
protocol LaunchControl: Sendable {
    /// Labels somebody switched on or off. This counts for more than what their files say.
    func overrides() throws -> [String: Bool]
    func setEnabled(_ enabled: Bool, label: String) throws
    func start(_ plist: URL) throws
    func stop(label: String) throws
}

protocol OpenApps: Sendable {
    func list() -> [AppRef]
    /// Everything that is running, also what has no window.
    func programs() -> [RunningProgram]
    /// Asks it to quit. It can take its time, or refuse.
    func quit(_ program: RunningProgram)
}

struct RunningProgram: Hashable, Sendable {
    let id: Int32
    let path: String

    /// What Activity Monitor calls it: "Compass Helper" for a program in Compass Helper.app.
    var name: String {
        let parts = Paths.parts(path)
        return parts.last { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) } ?? parts.last.map(String.init) ?? path
    }
}

/// Runs command-line tools: directly, never through a shell.
protocol CommandRunner: Sendable {
    func run(_ tool: String, _ arguments: [String]) throws -> CommandResult
}

struct CommandResult: Sendable {
    let status: Int32
    let output: Data
}
