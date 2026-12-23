import SwiftUI

/// The installed apps on the left, the chosen one with its leftovers on the right.
struct AppsView: View {
    let model: AppModel
    @ObservedObject var apps: AppsModel
    @ObservedObject var trash: TrashModel

    var body: some View {
        Group {
            if apps.entries.isEmpty {
                if apps.isLoading { WaitingPage(text: "Looking at your apps") } else {
                    EmptyPage(symbol: "square.grid.2x2", title: "No apps found", text: "There is nothing in your Applications folder that can be uninstalled.") {
                        Button("Look again", action: model.loadApps).controlSize(.large)
                    }
                }
            } else {
                HStack(spacing: 0) {
                    list.frame(width: 330)
                    Divider()
                    detail.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .onAppear { if apps.entries.isEmpty, !apps.isLoading { model.loadApps() } }
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                SearchField(text: $apps.search).accessibilityLabel("Search your apps")
                Picker("Order", selection: $apps.order) { ForEach(AppsModel.Order.allCases) { Text($0.rawValue).tag($0) } }
                    .labelsHidden()
                    .fixedSize()
            }
            .padding(12)
            List(selection: Binding(get: { apps.chosen?.id }, set: { id in choose(id) })) {
                ForEach(apps.shown) { AppRow(entry: $0, isSelected: $0.id == apps.chosen?.id) }
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
        }
    }

    private func choose(_ id: AppEntry.ID?) {
        // An app that is in the Trash is not in the list, but its page stays as long as it has files to show.
        guard id != nil || apps.state != .gone else { return }
        apps.choose(apps.entries.first { $0.id == id }, model.preferences.choices)
    }

    @ViewBuilder private var detail: some View {
        if let chosen = apps.chosen {
            AppDetail(model: model, apps: apps, trash: trash, entry: chosen)
        } else {
            VStack(spacing: 0) {
                TrashCard(model: model, trash: trash).padding(20)
                EmptyPage(symbol: "square.grid.2x2", title: "Choose an app", text: "You will see the files in your Library that carry its ID, and can move them to the Trash together with the app.") { EmptyView() }
            }
        }
    }
}

private struct AppRow: View {
    let entry: AppEntry
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            AppIcon(app: entry.app.ref, side: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.app.ref.name).lineLimit(1)
                Text(entry.lastOpened.map { "Opened \(Wording.ago($0))" } ?? "No date known").font(.callout).foregroundStyle(detail)
            }
            Spacer()
            Text(Wording.size(entry.bytes)).monospacedDigit().foregroundStyle(detail)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    /// Soft text is too faint on the color of a selection.
    private var detail: Color { isSelected ? .primary : .softText }
}
