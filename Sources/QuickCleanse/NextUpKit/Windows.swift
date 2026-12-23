import AppKit
import SwiftUI

/// An ordinary window around a SwiftUI view, for settings and the welcome screen. When it closes it lets go
/// of the view, which would otherwise go on updating unseen, and makes a new one for the next time.
@MainActor
final class HostWindow: NSObject {
    private let shell: NSWindow
    private let makeContent: () -> NSViewController

    /// The window with its view in it.
    var window: NSWindow {
        if shell.contentViewController == nil {
            let place = shell.frame
            fill()
            if shell.styleMask.contains(.resizable) {
                shell.setFrame(place, display: false)
            } else {
                shell.setFrameTopLeftPoint(CGPoint(x: place.minX, y: place.maxY))
            }
        }
        return shell
    }

    init(title: String, @ViewBuilder content: () -> some View) {
        let view = content()
        makeContent = { NSHostingController(rootView: view) }
        shell = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        super.init()
        shell.title = title
        shell.isReleasedWhenClosed = false
        fill()
        shell.center()
        NotificationCenter.default.addObserver(self, selector: #selector(willClose), name: NSWindow.willCloseNotification, object: shell)
    }

    /// A menu bar app is never in front by itself, so it has to step forward first.
    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        shell.close()
    }

    @objc private func willClose() {
        Task {
            // It takes a moment to fade out, and somebody may open it again.
            try? await Task.sleep(for: .seconds(1))
            if !shell.isVisible { empty() }
        }
    }

    private func empty() {
        let place = shell.frame
        shell.contentViewController = nil
        shell.contentView = NSView()
        shell.setFrame(place, display: false)
    }

    private func fill() {
        let content = makeContent()
        shell.contentViewController = content
        // By itself the window would get its size on screen, too late to be put in the right place.
        shell.layoutIfNeeded()
        shell.setContentSize(content.view.fittingSize)
    }
}

/// The first thing people see: what the app does, and why it is about to ask for anything.
struct WelcomeView<Extra: View>: View {
    struct Point: Identifiable {
        let symbol: String
        let title: String
        let text: String
        var id: String { title }
    }

    let title: String
    let points: [Point]
    let button: String
    let start: () -> Void
    @ViewBuilder let extra: () -> Extra

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 84, height: 84)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.title.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 16) {
                ForEach(points) { point in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: point.symbol)
                            .font(.title2)
                            .foregroundStyle(.tint)
                            .frame(width: 30)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(point.title).font(.headline)
                            Text(point.text).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            extra()
            Button(action: start) {
                Text(button).frame(minWidth: 160)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
        .padding(EdgeInsets(top: 40, leading: 36, bottom: 28, trailing: 36))
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}
