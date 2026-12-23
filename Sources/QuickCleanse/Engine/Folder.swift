import Foundation

/// Lists folders for the scanners.
enum Folder {
    /// Everything in a folder except hidden items, by name. Empty when there is no such folder.
    static func contents(of folder: URL, page: SettingsPage = .fullDiskAccess, _ report: (ScanEvent) -> Void) -> [URL] {
        do {
            return try FileManager.default.contentsOfDirectory(atPath: folder.path)
                .filter { !$0.hasPrefix(".") }
                .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
                .map(folder.appendingPathComponent)
        } catch CocoaError.fileReadNoPermission {
            report(.closed(ClosedFolder(url: folder, page: page)))
        } catch {}
        return []
    }
}
