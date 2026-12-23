import AppKit

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let run: @MainActor () -> Void

    init(_ title: String, key: String = "", symbol: String? = nil, run: @escaping @MainActor () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(chosen(_:)), keyEquivalent: key)
        target = self
        image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("not used") }

    @objc @MainActor private func chosen(_ sender: Any?) { run() }
}

@MainActor
enum NextUpMenu {
    /// The menus at the top of the screen. A menu bar app needs them too: without an Edit menu,
    /// Command-C and Command-V do nothing in its text fields.
    static func installMainMenu(settings: @escaping @MainActor () -> Void) {
        let app = NextUp.appName
        let main = NSMenu()
        func add(_ title: String, _ items: [NSMenuItem]) {
            let menu = NSMenu(title: title)
            menu.items = items
            let holder = NSMenuItem()
            holder.submenu = menu
            main.addItem(holder)
        }
        func item(_ title: String, _ action: String, _ key: String, _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: Selector((action)), keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            return item
        }
        add(app, [
            ActionItem("About \(app)", run: showAbout),
            .separator(),
            ActionItem("Settings…", key: ",", run: settings),
            .separator(),
            item("Hide \(app)", "hide:", "h"),
            item("Hide Others", "hideOtherApplications:", "h", [.command, .option]),
            .separator(),
            item("Quit \(app)", "terminate:", "q"),
        ])
        add("Edit", [
            item("Undo", "undo:", "z"),
            item("Redo", "redo:", "z", [.command, .shift]),
            .separator(),
            item("Cut", "cut:", "x"),
            item("Copy", "copy:", "c"),
            item("Paste", "paste:", "v"),
            item("Select All", "selectAll:", "a"),
        ])
        add("Window", [
            item("Minimize", "performMiniaturize:", "m"),
            item("Close", "performClose:", "w"),
        ])
        NSApplication.shared.mainMenu = main
    }

    /// The last items of every menu bar menu.
    static func closingItems(settings: @escaping @MainActor () -> Void) -> [NSMenuItem] {
        var items: [NSMenuItem] = [ActionItem("Settings…", key: ",", run: settings), ActionItem("About \(NextUp.appName)", run: showAbout)]
        #if !APPSTORE
        items += [
            ActionItem("Check for Updates…") { NSWorkspace.shared.open(NextUp.releases) },
            ActionItem("More Apps by NextUp Technologies") { NSWorkspace.shared.open(NextUp.macApps) },
        ]
        #endif
        items += [
            .separator(),
            NSMenuItem(title: "Quit \(NextUp.appName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"),
        ]
        return items
    }

    static func showAbout() {
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        centered.paragraphSpacing = 4
        let credits = NSMutableAttributedString()
        var links = [("Help", NextUp.help), ("Privacy", NextUp.privacy)]
        #if !APPSTORE
        links.insert(("More apps by NextUp Technologies", NextUp.macApps), at: 0)
        #endif
        for (title, link) in links {
            credits.append(NSAttributedString(string: (credits.length == 0 ? "" : "\n") + title, attributes: [
                .link: link, .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize), .paragraphStyle: centered,
            ]))
        }
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }
}
