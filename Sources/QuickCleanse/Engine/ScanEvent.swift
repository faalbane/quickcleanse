import Foundation

/// What a scan reports while it runs.
enum ScanEvent: Sendable {
    /// What it is looking at now, for the progress line.
    case looking(String)
    case found(Finding)
    case closed(ClosedFolder)
    /// A folder the person chose that is not there, such as one on a disk that is not connected.
    case missing(URL)
}

/// A folder macOS would not open, and the page of System Settings that changes this.
struct ClosedFolder: Hashable, Sendable {
    let url: URL
    let page: SettingsPage
}
