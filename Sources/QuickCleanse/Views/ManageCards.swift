import SwiftUI

/// The ways to the sections that manage what is on the Mac.
struct ManageCards: View {
    let model: AppModel
    @ObservedObject var apps: AppsModel
    @ObservedObject var numbers: LiveNumbers
    @ObservedObject var startup: StartupModel

    var body: some View {
        HStack(spacing: 14) {
            card(.apps, apps.entries.isEmpty ? (apps.isLoading ? "Looking" : "Uninstall") : Wording.count(apps.entries.count, "app"),
                 unused == 0 ? "Remove an app and the files that carry its ID" : "\(Wording.count(unused, "app")) not opened for 6 months")
            card(.memory, memoryValue, memoryText)
            card(.startup, startup.isLoaded ? Wording.count(startup.items.count, "item") : "Startup items",
                 startup.broken == 0 ? "What macOS opens by itself" : "\(startup.broken) \(startup.broken == 1 ? "starts a program that is" : "start programs that are") gone")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func card(_ pane: Pane, _ value: String, _ text: String) -> some View {
        Button { model.pane = pane } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(pane.title, systemImage: pane.symbol).font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                }
                Text(value).font(.title2.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                Text(text).font(.callout).foregroundStyle(Color.softText).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .card()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var unused: Int {
        let limit = Date(timeIntervalSinceNow: -182 * .day)
        return apps.entries.filter { $0.lastOpened.map { $0 < limit } ?? false }.count
    }

    private var memoryValue: String {
        guard let memory = numbers.health.memory else { return "Open apps" }
        return "\(Wording.memory(memory.used)) in use"
    }

    private var memoryText: String {
        guard let memory = numbers.health.memory else { return "How much memory each one uses" }
        switch memory.pressure {
        case .normal: return "Of \(Wording.memory(memory.total)). Your Mac has enough."
        case .high: return "Of \(Wording.memory(memory.total)). It is getting tight."
        case .critical: return "Of \(Wording.memory(memory.total)). Quit an app you are not using."
        }
    }
}
