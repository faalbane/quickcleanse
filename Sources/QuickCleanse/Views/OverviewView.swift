import SwiftUI

/// What is on the disk, what was found, and one button.
struct OverviewView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        GeometryReader { area in
            ScrollView {
                VStack(spacing: 14) {
                    FoundCard(model: model, junk: model.junk, developer: model.developer, largeFiles: model.largeFiles)
                    TrashCard(model: model, trash: model.trash)
                    DiskCard(numbers: model.numbers, junk: model.junk, developer: model.developer, largeFiles: model.largeFiles)
                    ManageCards(model: model, apps: model.apps, numbers: model.numbers, startup: model.startup)
                }
                .padding(20)
                .frame(maxWidth: 980, minHeight: area.size.height, alignment: .top)
                .frame(maxWidth: .infinity)
            }
        }
        .task(id: model.isWindowVisible) {
            if model.isWindowVisible { await model.numbers.watchHealth() }
        }
    }
}
