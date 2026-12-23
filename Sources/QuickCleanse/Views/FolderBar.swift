import SwiftUI

/// The folders the person chose to look in, with a way to add and remove them.
struct FolderBar: View {
    let model: AppModel
    let list: FindingList
    let choices: Choices

    private var folders: [URL] { list.scan == .developer ? choices.projectFolders : choices.largeFileFolders }

    var body: some View {
        HStack(spacing: 8) {
            Text(list.scan == .developer ? "Projects in" : "Looking in").foregroundStyle(Color.softText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(folders, id: \.self) { folder in
                        HStack(spacing: 5) {
                            Image(systemName: "folder").foregroundStyle(Look.accent).accessibilityHidden(true)
                            Text(folder == model.places.home ? "Home folder" : folder.lastPathComponent)
                            Button { model.removeFolder(folder, from: list) } label: {
                                Image(systemName: "xmark").font(.caption2.weight(.bold)).foregroundStyle(.secondary).padding(3).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Stop looking in \(folder.lastPathComponent)")
                            .help("Stop looking here")
                        }
                        .padding(.leading, 9)
                        .padding(.trailing, 5)
                        .padding(.vertical, 4)
                        .background(.quaternary.opacity(0.6), in: Capsule())
                        .help(Wording.path(folder, home: model.places.home))
                    }
                    Button { model.addFolders(to: list) } label: { Label(folders.isEmpty ? "Choose folders…" : "Add…", systemImage: "plus") }
                        .buttonStyle(.borderless)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .font(.callout)
    }
}
