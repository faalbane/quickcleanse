import SwiftUI

/// A small button with only a symbol. VoiceOver and a tooltip say what it does.
struct IconButton: View {
    let symbol: String
    let title: String
    /// What it is about, for people who cannot see which row it is in.
    let item: String
    let press: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: press) { Image(systemName: symbol).frame(width: 24, height: 24).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .foregroundStyle(isHovered ? .primary : .secondary)
            .onHover { isHovered = $0 }
            .accessibilityLabel("\(title): \(item)")
            .help(title)
    }
}

extension IconButton {
    /// Shows an item in Finder.
    init(revealing url: URL, _ item: String, in model: AppModel) {
        self.init(symbol: "magnifyingglass", title: "Show in Finder", item: item) { model.showInFinder(url) }
    }
}
