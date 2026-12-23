import Foundation

/// Which item this is, whatever its name and place. Two items on a disk never share one, so it gives away
/// a file that has taken the place of the one that was scanned.
struct FileIdentity: Hashable, Codable, Sendable {
    enum Kind: String, Codable, Sendable { case file, folder, link, other }

    let kind: Kind
    let number: UInt64
    let bornNanoseconds: Int64

    init(_ status: stat) {
        kind = Kind(mode: status.st_mode)
        number = status.st_ino
        // A disk can hold any date, also one of the year 1601 that does not fit. It is only compared, so it may wrap.
        bornNanoseconds = Int64(status.st_birthtimespec.tv_sec) &* 1_000_000_000 &+ Int64(status.st_birthtimespec.tv_nsec)
    }
}

extension FileIdentity.Kind {
    init(mode: mode_t) {
        switch mode & S_IFMT {
        case S_IFREG: self = .file
        case S_IFDIR: self = .folder
        case S_IFLNK: self = .link
        default: self = .other
        }
    }
}

/// What the disk says about one item. A symbolic link is described itself, not what it points to.
struct FileFacts: Sendable {
    enum Problem: Error, Equatable { case gone, notAllowed, failed(Int32) }

    let identity: FileIdentity
    let disk: Int32
    /// The path with links in the folders above it followed.
    let realPath: String
    /// Locked in Finder, or protected by macOS.
    let isLocked: Bool

    init(at url: URL) throws(Problem) {
        var status = stat()
        guard lstat(url.path, &status) == 0 else {
            switch errno {
            case ENOENT, ENOTDIR: throw .gone
            case EPERM, EACCES: throw .notAllowed
            default: throw .failed(errno)
            }
        }
        let name = url.lastPathComponent
        guard !["", "/", ".", ".."].contains(name),
              let folder = Paths.resolved(url.deletingLastPathComponent().path)
        else { throw .gone }
        self.init(identity: FileIdentity(status), disk: status.st_dev, realPath: "\(folder)/\(name)",
                  isLocked: status.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE | SF_RESTRICTED | SF_NOUNLINK) != 0)
    }

    init(identity: FileIdentity, disk: Int32, realPath: String, isLocked: Bool) {
        self.identity = identity
        self.disk = disk
        self.realPath = realPath
        self.isLocked = isLocked
    }
}
