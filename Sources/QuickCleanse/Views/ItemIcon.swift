import SwiftUI
import UniformTypeIdentifiers

/// The icon of an app, or a symbol where macOS has none.
struct AppIcon: View {
    @EnvironmentObject private var model: AppModel
    let app: AppRef?
    var symbol = "app.dashed"
    var side: CGFloat = 28

    var body: some View {
        Group {
            if let icon = app.flatMap(model.desktop.icon) {
                Image(nsImage: icon).resizable()
            } else {
                SymbolTile(symbol: symbol, side: side)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

struct SymbolTile: View {
    let symbol: String
    var side: CGFloat = 28

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: side * 0.46))
            .foregroundStyle(Look.accent)
            .frame(width: side, height: side)
            .background(Look.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: side * 0.24, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// What to show next to a finding: its app, the kind of file, or the kind of thing it is.
struct FindingIcon: View {
    let finding: Finding

    var body: some View {
        if finding.category == .largeFile || finding.category == .installer {
            Image(nsImage: NSWorkspace.shared.icon(for: UTType(filenameExtension: finding.url.pathExtension) ?? .data))
                .resizable()
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
        } else {
            AppIcon(app: finding.owners.count == 1 && !finding.category.needsPro ? finding.owners[0] : nil, symbol: finding.category.symbol)
        }
    }
}
