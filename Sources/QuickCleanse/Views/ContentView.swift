import QuickLook
import SwiftUI

/// The right side of the window.
struct ContentView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        page
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
            .tint(Look.accent)
            .environmentObject(model)
            .sheet(isPresented: $model.isAskingForPro) { ProSheet(pro: model.pro) }
            .alert("That folder cannot be added", isPresented: Binding(get: { model.folderProblem != nil }, set: { if !$0 { model.folderProblem = nil } })) {
                Button("OK") {}
            } message: {
                Text(model.folderProblem ?? "")
            }
            .quickLookPreview($model.previewed)
    }

    @ViewBuilder private var page: some View {
        switch model.pane {
        case .overview: OverviewView(model: model)
        case .junk: FindingsView(model: model, list: model.junk, trash: model.trash, preferences: model.preferences)
        case .developer: FindingsView(model: model, list: model.developer, trash: model.trash, preferences: model.preferences)
        case .largeFiles: FindingsView(model: model, list: model.largeFiles, trash: model.trash, preferences: model.preferences)
        case .apps: AppsView(model: model, apps: model.apps, trash: model.trash)
        case .memory: MemoryView(model: model, numbers: model.numbers)
        case .startup: StartupView(model: model, startup: model.startup, trash: model.trash)
        }
    }
}
