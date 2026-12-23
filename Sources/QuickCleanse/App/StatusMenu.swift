import AppKit
import Combine

/// The icon in the menu bar, for as long as this object exists. Its numbers are read when the menu opens,
/// and not before.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let numbers: LiveNumbers
    private let disk = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let memory = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var refreshing: AnyCancellable?

    init(numbers: LiveNumbers, open: @escaping @MainActor () -> Void, settings: @escaping @MainActor () -> Void) {
        self.numbers = numbers
        super.init()
        item.button?.image = Self.icon
        item.button?.toolTip = "QuickCleanse"
        let menu = NSMenu()
        menu.autoenablesItems = false
        for line in [disk, memory] { line.isEnabled = false }
        menu.items = [disk, memory, .separator(), ActionItem("Open QuickCleanse", run: open), .separator()] + NextUpMenu.closingItems(settings: settings)
        menu.delegate = self
        item.menu = menu
        refreshing = numbers.$health.sink { [disk, memory] health in
            disk.title = health.disk.map { "\(Wording.size($0.available)) free of \(Wording.size($0.total))" } ?? "Reading the disk"
            memory.title = health.memory.map { "Memory pressure is \($0.pressure.name)" } ?? "Reading the memory"
        }
    }

    func menuWillOpen(_ menu: NSMenu) { Task { await numbers.refreshHealth() } }

    /// The broom of the app icon, in the color of the menu bar.
    private static let icon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { area in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(Broom(isBold: true).path(in: area.insetBy(dx: 1, dy: 1)).cgPath)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "QuickCleanse"
        return image
    }()
}

extension MemoryUse.Pressure {
    var name: String {
        switch self {
        case .normal: return "normal"
        case .high: return "high"
        case .critical: return "very high"
        }
    }
}
