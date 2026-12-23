import Foundation

/// The real Trash.
struct SystemTrash: FileMover {
    func trash(_ url: URL) throws -> URL {
        var place: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &place)
        // macOS always says where. A guess could name something older in the Trash, and the old place names nothing.
        return place as URL? ?? url
    }

    func move(_ url: URL, to destination: URL) throws {
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: url, to: destination)
    }

    func erase(_ url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
