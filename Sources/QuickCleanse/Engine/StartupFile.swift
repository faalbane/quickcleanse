import Foundation

/// The property list that tells macOS to start a program by itself.
struct StartupFile: Sendable {
    let label: String
    /// Nil when it names no program, or only one that macOS looks up by name.
    let program: String?
    let isDisabled: Bool

    init?(at url: URL) {
        guard let data = try? Data(contentsOf: url),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let label = info["Label"] as? String, !label.isEmpty
        else { return nil }
        self.label = label
        let command = info["Program"] as? String ?? (info["ProgramArguments"] as? [String])?.first
        program = command.flatMap { $0.hasPrefix("/") ? $0 : nil }
        isDisabled = info["Disabled"] as? Bool ?? false
    }

    static func isAgent(_ url: URL) -> Bool {
        url.pathExtension == "plist" && url.deletingLastPathComponent().lastPathComponent == "LaunchAgents"
    }
}
