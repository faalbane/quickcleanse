import Foundation

struct ProcessUsage: Sendable {
    let path: String
    let bytes: Int64
}

struct OpenApp: Hashable, Sendable {
    let ref: AppRef
    let path: String
}

/// What one open app takes up, with its helpers.
struct AppMemory: Identifiable, Hashable, Sendable {
    let name: String
    /// Nil when there is no app to quit.
    let app: AppRef?
    var bytes: Int64 = 0
    var processes = 0

    var id: String { app?.bundleID ?? name }
}

enum MemoryTable {
    /// Largest first.
    static func rows(for apps: [OpenApp], from usage: [ProcessUsage]) -> [AppMemory] {
        let outermost = apps.filter { app in !apps.contains { Paths.depth(of: app.path, below: $0.path) != nil } }
        var rows = outermost.map { AppMemory(name: $0.ref.name, app: $0.ref) }
        var webPages = AppMemory(name: "Web pages in Safari and other apps", app: nil)
        for process in usage {
            if let index = outermost.firstIndex(where: { Paths.depth(of: process.path, below: $0.path) != nil }) {
                rows[index].bytes += process.bytes
                rows[index].processes += 1
            } else if process.path.hasSuffix("/com.apple.WebKit.WebContent") {
                // macOS runs these outside the app that shows the page, and does not say which app that is.
                webPages.bytes += process.bytes
                webPages.processes += 1
            }
        }
        return (rows + [webPages]).filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
    }
}
