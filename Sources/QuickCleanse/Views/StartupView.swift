import SwiftUI

/// Programs that start by themselves: the person's own can be switched, the others are only shown.
struct StartupView: View {
    let model: AppModel
    @ObservedObject var startup: StartupModel
    @ObservedObject var trash: TrashModel

    var body: some View {
        Group {
            if !startup.isLoaded { WaitingPage(text: "Looking at what starts by itself") } else { content }
        }
        .onAppear { if !startup.isLoaded { model.loadStartup() } }
    }

    private var content: some View {
        TrashScroll(trash: trash) {
            LazyVStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    Text("Many apps add a small program that macOS starts when you log in. Switch off what you do not need: the app itself keeps working.")
                        .foregroundStyle(Color.softText)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 20)
                    Button("Open Login Items", action: model.desktop.openLoginItems).help("Apps that open at login are in System Settings")
                }
                TrashCard(model: model, trash: trash)
                group(.person, "Yours", "Started for you only. You can switch them off or remove them.")
                group(.everyone, "For everyone on this Mac", "Put there by an installer, which asked for a password. Remove the app they belong to, or use its uninstaller.")
                group(.service, "In the background", "They run before anyone logs in. QuickCleanse shows them, and leaves them alone.")
                if startup.items.isEmpty { Text("No app has put anything here.").foregroundStyle(Color.softText).frame(maxWidth: .infinity).padding(40) }
            }
        }
    }

    @ViewBuilder private func group(_ place: StartupItem.Place, _ title: String, _ text: String) -> some View {
        let items = startup.items.filter { $0.place == place }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(title).font(.headline)
                        Text(items.count.formatted()).foregroundStyle(Color.softText)
                    }
                    Text(text).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
                }
                .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                ForEach(items) { StartupRow(model: model, startup: startup, item: $0, isBusy: trash.work != nil) }
            }
            .card(padding: 0)
        }
    }
}

private struct StartupRow: View {
    let model: AppModel
    @ObservedObject var startup: StartupModel
    let item: StartupItem
    let isBusy: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().padding(.leading, 56)
            HStack(spacing: 12) {
                AppIcon(app: item.owners.first, symbol: item.isProgramMissing ? "questionmark.folder" : "power", side: 28)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 8) {
                        Text(item.name).lineLimit(1)
                        if item.isProgramMissing {
                            Label("Its program is gone", systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(Look.caution)
                        }
                    }
                    Text(item.isProgramMissing ? "Safe to remove: it has nothing left to start." : item.label).font(.callout).foregroundStyle(Color.softText).lineLimit(1).truncationMode(.middle)
                }
                .help(item.program ?? item.url.path)
                Spacer(minLength: 12)
                controls
            }
            .padding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 12))
            if startup.problem?.item == item.id, let text = startup.problem?.text {
                ProblemText(text).padding(EdgeInsets(top: 0, leading: 56, bottom: 10, trailing: 16))
            }
        }
        .contextMenu { Button("Show in Finder") { model.showInFinder(item.url) } }
    }

    @ViewBuilder private var controls: some View {
        if let finding = item.finding {
            Button("Move to Trash") { Task { await model.move([finding]) } }.disabled(isBusy).accessibilityLabel("Move \(item.name) to Trash")
        }
        if item.canSwitch {
            Toggle(item.name, isOn: Binding(get: { item.isOn }, set: { on in Task { await model.setStartup(item, on: on) } }))
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(startup.changing != nil)
                .accessibilityLabel("Start \(item.name) at login")
        } else {
            Text(item.isOn ? "On" : "Off").foregroundStyle(Color.softText)
            IconButton(revealing: item.url, item.name, in: model)
        }
    }
}
