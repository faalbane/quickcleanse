import SwiftUI

struct SettingsView: View {
    let model: AppModel
    @ObservedObject var preferences: Preferences
    @ObservedObject var pro: ProAccess
    @ObservedObject var button: FloatingPanel

    var body: some View {
        Form {
            Section("QuickCleanse") {
                LaunchAtLoginToggle()
                Toggle("Show in the menu bar", isOn: $preferences.showsMenuBarIcon)
                VStack(alignment: .leading, spacing: 3) {
                    Toggle("Show a floating button", isOn: Binding(get: { button.isShown }, set: { button.isShown = $0 }))
                    Text("It stays above other windows and opens QuickCleanse. Drag it where you like.").font(.caption).foregroundStyle(Color.softText)
                }
            }
            KeepListSection(model: model, preferences: preferences)
            Section("License") { LicenseSection(license: pro.license) }
            NextUpFooter()
        }
        .formStyle(.grouped)
        .tint(Look.accent)
        .environmentObject(model)
        .frame(width: 500, height: 560)
    }
}

/// Apps and folders that QuickCleanse never touches.
private struct KeepListSection: View {
    let model: AppModel
    @ObservedObject var preferences: Preferences

    private var keep: KeepList { preferences.choices.keep }

    var body: some View {
        Section {
            ForEach(keep.apps, id: \.bundleID) { app in
                row(app.name, icon: AppIcon(app: app, side: 20)) { preferences.choices.keep.apps.removeAll { $0 == app } }
            }
            ForEach(keep.folders, id: \.self) { folder in
                row(Wording.path(folder, home: model.places.home), icon: SymbolTile(symbol: "folder", side: 20)) { preferences.choices.keep.folders.removeAll { $0 == folder } }
            }
            HStack {
                Button("Add app…") { model.desktop.chooseApps("Choose apps to leave alone.").forEach(model.keep) }
                Button("Add folder…") { model.desktop.chooseFolders("Choose folders to leave alone.").forEach(model.keep) }
            }
        } header: {
            Text("Keep list")
        } footer: {
            Text("QuickCleanse never moves, quits or switches off what is on this list.").font(.caption).foregroundStyle(Color.softText).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ title: String, icon: some View, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            icon
            Text(title).lineLimit(1).truncationMode(.middle)
            Spacer()
            Button(action: remove) { Image(systemName: "minus.circle").contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Take \(title) off the keep list")
                .help("Take off the keep list")
        }
    }
}
