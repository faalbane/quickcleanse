import Foundation

/// The numbers on the overview and in the menu bar.
struct Health: Equatable, Sendable {
    var disk: DiskUse?
    var memory: MemoryUse?
}

struct DiskUse: Equatable, Sendable {
    let name: String
    let total: Int64
    /// What Finder calls available: free space, and space macOS can free by itself.
    let available: Int64

    var used: Int64 { max(0, total - available) }
}

struct MemoryUse: Equatable, Sendable {
    enum Pressure: Sendable {
        case normal, high, critical

        /// As macOS reports it: 1, 2 or 4.
        init(level: Int32) { self = level >= 4 ? .critical : level >= 2 ? .high : .normal }
    }

    let total: Int64
    let used: Int64
    let swap: Int64
    let pressure: Pressure

    var share: Double { total > 0 ? Double(used) / Double(total) : 0 }

    /// The same sum as "Memory Used" in Activity Monitor.
    static func used(internalPages: Int64, purgeable: Int64, wired: Int64, compressed: Int64, pageSize: Int64) -> Int64 {
        (max(0, internalPages - purgeable) + wired + compressed) * pageSize
    }
}
