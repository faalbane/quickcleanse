import Foundation

/// Adds up what items take on disk. It remembers files that have several hard links, so that such a file
/// counts once however many of the items hold it. Use one for each scan.
final class DiskUsage {
    struct Measurement {
        var bytes: Int64 = 0
        var contents = Contents()
        var holdsAnotherDisk = false
    }

    private struct LinkedFile: Hashable {
        let disk: dev_t
        let number: UInt64
    }

    private var counted: Set<LinkedFile> = []

    func measure(_ url: URL) -> Measurement {
        var total = Measurement()
        let walk = FileWalk(url) { item in
            // Finder writes this file when someone only looks at the folder.
            guard !item.isNamed(".DS_Store") else { return .goOn }
            let status = item.status
            total.contents.items += 1
            if item.kind == .file {
                total.contents.newest = max(total.contents.newest ?? .distantPast, status.st_mtimespec.date)
                if status.st_nlink > 1, !counted.insert(LinkedFile(disk: status.st_dev, number: status.st_ino)).inserted { return .goOn }
            }
            total.bytes = min(total.bytes + status.bytesOnDisk, stat.mostBytes)
            return .goOn
        }
        total.holdsAnotherDisk = walk.metAnotherDisk
        return total
    }
}

// A damaged or foreign disk can report any number. None of them may end the scan with a crash.

extension stat {
    /// A thousand terabytes. Nothing on a Mac takes up more.
    static let mostBytes: Int64 = 1 << 50

    var bytesOnDisk: Int64 { min(max(0, Int64(st_blocks)), Self.mostBytes / 512) * 512 }
}

extension timespec {
    var date: Date { min(max(Date(timeIntervalSince1970: TimeInterval(tv_sec) + TimeInterval(tv_nsec) / 1_000_000_000), .distantPast), .distantFuture) }
}
