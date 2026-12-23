import SwiftUI

/// A small button above other windows that opens QuickCleanse. Off until it is switched on in Settings.
@MainActor
enum FloatingButton {
    static let positionKey = "\(name).position"
    private static let name = "floatingButton"
    private static let side: CGFloat = 60

    static func make(defaults: UserDefaults, open: @escaping () -> Void) -> FloatingPanel {
        let hidden = "\(name).hidden"
        if defaults.object(forKey: hidden) == nil { defaults.set(true, forKey: hidden) }
        let panel = FloatingPanel(name: name, size: CGSize(width: side, height: side), corner: .bottomRight, defaults: defaults)
        panel.showsOverFullScreenApps = false
        panel.setContent(FloatingButtonView(panel: panel, open: open))
        return panel
    }
}

private struct FloatingButtonView: View {
    let panel: FloatingPanel
    let open: () -> Void
    @State private var isHovered = false

    var body: some View {
        SweptRing(width: 4)
            .overlay { Broom().fill(.white).padding(6) }
            .padding(8)
            .background(Look.night, in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.14)))
            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
            .scaleEffect(isHovered ? 1.05 : 1)
            .padding(5)
            .onHover { isHovered = $0 }
            .dragsPanel(panel, onClick: open)
            .accessibilityLabel("Open QuickCleanse")
            .help("Open QuickCleanse. Drag to move this button.")
    }
}
