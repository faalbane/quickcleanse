import SwiftUI

extension Color {
    /// For small text. `.secondary` is too faint on white: 3.9 to 1, where 4.5 is the least people need.
    static let softText = Color.primary.opacity(0.68)
}

/// What went wrong, in small text under the control it is about. Only the sign is red: red words are hard
/// to read on white.
struct ProblemText: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
        }
        .font(.caption)
    }
}

/// The last block of every app's settings: version and links.
struct NextUpFooter: View {
    var body: some View {
        VStack(spacing: 4) {
            #if !APPSTORE
            Link("More apps by NextUp Technologies", destination: NextUp.macApps)
            #endif
            HStack(spacing: 12) {
                Text("Version \(NextUp.version)")
                Link("Privacy", destination: NextUp.privacy)
                Link("Help", destination: NextUp.help)
                #if !APPSTORE
                Link("Buy me a coffee", destination: NextUp.coffee)
                #endif
            }
            .foregroundStyle(Color.softText)
        }
        .font(.caption)
        .frame(maxWidth: .infinity)
    }
}

struct LaunchAtLoginToggle: View {
    /// Nil until the switch is on screen. A default value would ask macOS again each time the view is made.
    @State private var known: LaunchAtLogin.State?
    @State private var problem: String?
    private var state: LaunchAtLogin.State { known ?? LaunchAtLogin.state }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Open at login", isOn: Binding(get: { state != .off }, set: { change($0) }))
            if state == .needsApproval {
                HStack(spacing: 6) {
                    Text("macOS needs you to allow this.")
                    Button("Open Login Items", action: LaunchAtLogin.openSystemSettings).buttonStyle(.link)
                }
                .font(.caption)
                .foregroundStyle(Color.softText)
            }
            if let problem { ProblemText(problem) }
        }
        .onAppear(perform: look)
        // People come back from System Settings, where they allowed it or turned it off.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in look() }
    }

    private func look() {
        if !NextUp.isDemo || known == nil { known = LaunchAtLogin.state }
    }

    private func change(_ on: Bool) {
        // In the demo only the switch itself moves.
        guard !NextUp.isDemo else { return known = on ? .on : .off }
        do {
            try LaunchAtLogin.set(on)
            problem = nil
        } catch {
            problem = "Could not change this: \(error.localizedDescription)"
        }
        known = LaunchAtLogin.state
    }
}
