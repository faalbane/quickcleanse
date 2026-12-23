import Foundation

/// Switches a person's own startup items on and off.
struct StartupSwitch: Sendable {
    let rules: SafetyRules
    let agents: any LaunchControl

    func set(_ item: StartupItem, on: Bool, pro: Bool) throws {
        guard pro else { throw ProRequired() }
        guard item.place == .person else { throw Refusal.outside }
        guard Self.isSafe(item.label) else { throw Refusal.apple }
        if let kept = rules.choices.keep.app(among: item.owners) { throw Refusal.kept(kept.name) }
        guard let file = StartupFile(at: item.url) else { throw Refusal.gone }
        guard file.label == item.label else { throw Refusal.replaced }

        try agents.setEnabled(on, label: item.label)
        if on { try agents.start(item.url) } else { try agents.stop(label: item.label) }
    }

    /// The label comes from a file that any program can write, and launchctl gets it as part of a path.
    static func isSafe(_ label: String) -> Bool {
        !label.contains("/") && !BundleID.isApple(label)
    }
}
