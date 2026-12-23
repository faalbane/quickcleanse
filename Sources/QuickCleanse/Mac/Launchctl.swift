import Foundation

/// Apple's launchctl, for the session of the person who is logged in.
struct Launchctl: LaunchControl {
    struct Failure: LocalizedError {
        let status: Int32
        var errorDescription: String? { "macOS did not make this change (launchctl error \(status)). Try again after you log in the next time." }
    }

    /// "No such process", "in progress" while it is still quitting, and "no such service".
    private static let notRunning: Set<Int32> = [3, 36, 113]
    /// What launchctl says when the item is running already.
    private static let alreadyRunning: Set<Int32> = [5, 37]

    let commands: any CommandRunner
    private let session = "gui/\(getuid())"

    init(commands: any CommandRunner) { self.commands = commands }

    func overrides() throws -> [String: Bool] {
        Self.overrides(in: String(decoding: try launchctl("print-disabled", session).output, as: UTF8.self))
    }

    func setEnabled(_ enabled: Bool, label: String) throws {
        try check(launchctl(enabled ? "enable" : "disable", "\(session)/\(label)"))
    }

    func start(_ plist: URL) throws {
        try check(launchctl("bootstrap", session, plist.path), accepting: Self.alreadyRunning)
    }

    func stop(label: String) throws {
        try check(launchctl("bootout", "\(session)/\(label)"), accepting: Self.notRunning)
    }

    /// Newer versions of macOS print `"label" => disabled`, older ones `"label" => true` for the same thing.
    static func overrides(in text: String) -> [String: Bool] {
        var found: [String: Bool] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.components(separatedBy: "\" => ")
            guard parts.count == 2, let quote = parts[0].firstIndex(of: "\"") else { continue }
            let label = String(parts[0][parts[0].index(after: quote)...])
            switch parts[1] {
            case "disabled", "true": found[label] = false
            case "enabled", "false": found[label] = true
            default: break
            }
        }
        return found
    }

    private func launchctl(_ arguments: String...) throws -> CommandResult {
        try commands.run("/bin/launchctl", arguments)
    }

    private func check(_ result: CommandResult, accepting accepted: Set<Int32> = []) throws {
        guard result.status == 0 || accepted.contains(result.status) else { throw Failure(status: result.status) }
    }
}
