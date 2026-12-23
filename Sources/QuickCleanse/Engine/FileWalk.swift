import Foundation

/// Goes through a folder tree. It never follows a symbolic link, never enters another disk, and never
/// opens a folder that iCloud has not downloaded, because that would download it.
struct FileWalk {
    struct Item {
        fileprivate let entry: UnsafeMutablePointer<FTSENT>

        var status: stat { entry.pointee.fts_statp.pointee }
        var kind: FileIdentity.Kind { FileIdentity.Kind(mode: entry.pointee.fts_statp.pointee.st_mode) }
        var path: String { String(cString: entry.pointee.fts_path) }
        var name: String { String(cString: namePointer) }
        /// 0 for the folder the walk began with.
        var depth: Int { Int(entry.pointee.fts_level) }

        /// Compares without making a string: a walk can meet a million names.
        func isNamed(_ name: StaticString) -> Bool {
            name.withUTF8Buffer { strcmp(namePointer, UnsafeRawPointer($0.baseAddress!).assumingMemoryBound(to: CChar.self)) == 0 }
        }

        var isHidden: Bool { namePointer.pointee == UInt8(ascii: ".") }

        private var namePointer: UnsafePointer<CChar> {
            UnsafePointer(entry.pointee.fts_path + Int(entry.pointee.fts_pathlen) - Int(entry.pointee.fts_namelen))
        }
    }

    enum Next { case goOn, skipFolder, stop }

    /// Folders macOS keeps closed until the person lets QuickCleanse in. Those of other people are not among
    /// them, because no setting opens those.
    private(set) var closedFolders: [URL] = []
    private(set) var metAnotherDisk = false

    /// Ends early when the task it runs in is cancelled.
    init(_ root: URL, visit: (Item) -> Next) {
        var paths: [UnsafeMutablePointer<CChar>?] = [strdup(root.path), nil]
        defer { free(paths[0]) }
        guard let stream = fts_open(&paths, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return }
        defer { fts_close(stream) }

        var disk: dev_t?
        var count = 0
        while let entry = fts_read(stream) {
            count += 1
            if count.isMultiple(of: 256), Task.isCancelled { return }
            switch Int32(entry.pointee.fts_info) {
            case FTS_DP: continue
            case FTS_DNR, FTS_ERR, FTS_NS:
                if entry.pointee.fts_errno == EPERM { closedFolders.append(URL(fileURLWithPath: String(cString: entry.pointee.fts_path))) }
                continue
            default: break
            }
            let item = Item(entry: entry)
            disk = disk ?? item.status.st_dev
            guard item.status.st_dev == disk else {
                metAnotherDisk = true
                continue
            }
            switch visit(item) {
            case .goOn where item.status.st_flags & UInt32(SF_DATALESS) == 0: break
            case .goOn, .skipFolder: fts_set(stream, entry, FTS_SKIP)
            case .stop: return
            }
        }
    }
}
