import Foundation

enum InstalledSimulators {
    /// Asks Xcode which simulators cannot start any more. Calls the tool inside Xcode itself, because the
    /// one in /usr/bin offers to install Apple's developer tools when they are missing.
    static func unavailable(_ commands: any CommandRunner) -> [Simulator] {
        guard let folder = try? commands.run("/usr/bin/xcode-select", ["--print-path"]), folder.status == 0 else { return [] }
        let simctl = String(decoding: folder.output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) + "/usr/bin/simctl"
        guard FileManager.default.isExecutableFile(atPath: simctl),
              let list = try? commands.run(simctl, ["list", "devices", "unavailable", "--json"]), list.status == 0
        else { return [] }
        return (try? Simulator.unavailable(in: list.output)) ?? []
    }
}
