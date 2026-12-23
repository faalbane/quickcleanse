import AppKit
import SwiftUI

/// Where a floating window goes. Only arithmetic, so it can be tested without a screen.
enum PanelPlacement {
    enum Corner { case bottomLeft, bottomRight, topLeft, topRight }

    /// Moves the window as little as possible to bring all of it inside the area.
    static func clamp(_ frame: CGRect, into area: CGRect) -> CGRect {
        var frame = frame
        frame.origin.x = max(area.minX, min(frame.minX, area.maxX - frame.width))
        frame.origin.y = max(area.minY, min(frame.minY, area.maxY - frame.height))
        return frame
    }

    /// The area that shows most of the window, or the nearest one when none shows any of it.
    static func home(of frame: CGRect, among areas: [CGRect]) -> CGRect? {
        func shown(_ area: CGRect) -> CGFloat {
            let part = area.intersection(frame)
            return part.isNull ? 0 : part.width * part.height
        }
        func distance(_ area: CGRect) -> CGFloat {
            let near = clamp(CGRect(x: frame.midX, y: frame.midY, width: 0, height: 0), into: area)
            return hypot(near.minX - frame.midX, near.minY - frame.midY)
        }
        let best = areas.max { shown($0) < shown($1) }
        return best.map(shown) == 0 ? areas.min { distance($0) < distance($1) } : best
    }

    static func resting(_ size: CGSize, in corner: Corner, of area: CGRect, margin: CGFloat) -> CGRect {
        let x = corner == .bottomLeft || corner == .topLeft ? area.minX + margin : area.maxX - margin - size.width
        let y = corner == .bottomLeft || corner == .bottomRight ? area.minY + margin : area.maxY - margin - size.height
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    /// Grows a window toward the middle of the area. The corner it returns is the one that stays put.
    static func grow(_ small: CGRect, to size: CGSize, in area: CGRect) -> (frame: CGRect, anchor: Corner) {
        let left = small.midX < area.midX
        let low = small.midY < area.midY
        let grown = CGRect(
            x: left ? small.minX : small.maxX - size.width,
            y: low ? small.minY : small.maxY - size.height,
            width: size.width, height: size.height
        )
        return (clamp(grown, into: area), low ? (left ? .bottomLeft : .bottomRight) : (left ? .topLeft : .topRight))
    }
}

/// A small window that stays on top of others, can be dragged anywhere, and comes back to where it
/// was left. It cannot end up off screen, also when a display is unplugged.
@MainActor
final class FloatingPanel: NSPanel, ObservableObject {
    /// The corner that stays put while the window is grown. Align the content to it.
    @Published private(set) var anchor: PanelPlacement.Corner

    private let name: String
    private let defaults: UserDefaults
    private let small: CGSize
    private let corner: PanelPlacement.Corner
    private let margin: CGFloat
    private var big: CGSize?
    /// Where the person put it. Kept when a missing display forces the window elsewhere for a while.
    private var home: CGPoint?
    private var drag: (mouse: CGPoint, origin: CGPoint)?

    /// - Parameters:
    ///   - name: the prefix of its saved settings.
    ///   - corner: where it sits until it is dragged, inside the Dock and the menu bar.
    ///   - oldHome: a position saved by an earlier version, used when there is no newer one.
    init(name: String, size: CGSize, corner: PanelPlacement.Corner, margin: CGFloat = 12, oldHome: CGPoint? = nil, defaults: UserDefaults = .standard) {
        self.name = name
        self.defaults = defaults
        self.corner = corner
        self.margin = margin
        small = size
        anchor = corner
        home = defaults.string(forKey: "\(name).position").map(NSPointFromString) ?? oldHome
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        becomesKeyOnlyIfNeeded = true
        allowsToolTipsWhenApplicationIsInactive = true
        showsOverFullScreenApps = true
        NotificationCenter.default.addObserver(self, selector: #selector(place), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        place()
    }

    override var canBecomeKey: Bool { true }

    var showsOverFullScreenApps: Bool {
        get { collectionBehavior.contains(.fullScreenAuxiliary) }
        set { collectionBehavior = [.canJoinAllSpaces, .stationary, newValue ? .fullScreenAuxiliary : .fullScreenNone] }
    }

    /// Whether the person wants to see it. Remembered between launches.
    var isShown: Bool {
        get { !defaults.bool(forKey: "\(name).hidden") }
        set {
            objectWillChange.send()
            defaults.set(!newValue, forKey: "\(name).hidden")
            showIfWanted()
        }
    }

    func showIfWanted() {
        if isShown { orderFrontRegardless() } else { orderOut(nil) }
    }

    func setContent(_ view: some View) {
        let hosting = NSHostingView(rootView: view)
        hosting.sizingOptions = []
        contentView = hosting
    }

    /// Makes room for a card next to the button. Nil goes back to the small size.
    func grow(to size: CGSize?) {
        big = size
        place()
    }

    /// Forgets where it was dragged to.
    func resetPosition() {
        home = nil
        defaults.removeObject(forKey: "\(name).position")
        place()
    }

    @objc private func place() {
        let screens = NSScreen.screens
        // The main screen is the one with the active window, which need not be the one this window is on.
        guard let main = (isVisible ? screen : nil) ?? NSScreen.main ?? screens.first else { return }
        // A place the person chose may be next to the Dock, so only the menu bar is out of bounds.
        let areas = screens.map { CGRect(x: $0.frame.minX, y: $0.frame.minY, width: $0.frame.width, height: $0.visibleFrame.maxY - $0.frame.minY) }
        let wanted = home.map { CGRect(origin: $0, size: small) }
            ?? PanelPlacement.resting(small, in: corner, of: main.visibleFrame, margin: margin)
        guard let area = PanelPlacement.home(of: wanted, among: areas) else { return }
        let resting = PanelPlacement.clamp(wanted, into: area)
        if let big {
            let grown = PanelPlacement.grow(resting, to: big, in: area)
            anchor = grown.anchor
            setFrame(grown.frame, display: true)
        } else {
            setFrame(resting, display: true)
        }
    }

    fileprivate func dragged() {
        let mouse = NSEvent.mouseLocation
        let start = drag ?? (mouse, frame.origin)
        drag = start
        setFrameOrigin(CGPoint(x: start.origin.x + mouse.x - start.mouse.x, y: start.origin.y + mouse.y - start.mouse.y))
    }

    fileprivate func dropped() {
        guard drag != nil else { return }
        drag = nil
        // The corner that stays put is where the small window goes when the big one closes.
        home = CGPoint(
            x: anchor == .bottomLeft || anchor == .topLeft || big == nil ? frame.minX : frame.maxX - small.width,
            y: anchor == .bottomLeft || anchor == .bottomRight || big == nil ? frame.minY : frame.maxY - small.height
        )
        place()
        home = big == nil ? frame.origin : home
        home.map { defaults.set(NSStringFromPoint($0), forKey: "\(name).position") }
    }
}

extension View {
    /// Drags the window from anywhere on this view. A press that does not move it counts as a click,
    /// which VoiceOver sees as a button.
    @MainActor func dragsPanel(_ panel: FloatingPanel, onClick: (() -> Void)? = nil) -> some View {
        modifier(PanelDrag(panel: panel, onClick: onClick))
    }
}

private struct PanelDrag: ViewModifier {
    let panel: FloatingPanel
    let onClick: (() -> Void)?
    @State private var moved = false

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { value in
                        moved = moved || hypot(value.translation.width, value.translation.height) > 4
                        if moved { panel.dragged() }
                    }
                    .onEnded { _ in
                        if moved { panel.dropped() } else { onClick?() }
                        moved = false
                    }
            )
            .accessibilityAddTraits(onClick == nil ? [] : .isButton)
            .accessibilityAction { onClick?() }
    }
}
