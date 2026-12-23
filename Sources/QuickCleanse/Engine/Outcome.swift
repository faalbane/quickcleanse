import Foundation

/// Something QuickCleanse moved to the Trash, with enough to put it back or to delete exactly it.
struct TrashedItem: Identifiable, Hashable, Codable, Sendable {
    let name: String
    let category: Category
    let bytes: Int64
    let original: URL
    let trashed: URL
    let identity: FileIdentity

    var id: URL { trashed }
}

struct Skipped: Identifiable, Hashable, Sendable {
    let name: String
    let url: URL
    let reason: Refusal

    var id: URL { url }
}

/// What really happened to a list of items.
struct Outcome: Equatable, Sendable {
    var done: [TrashedItem] = []
    var skipped: [Skipped] = []

    var bytes: Int64 { done.reduce(0) { $0 + $1.bytes } }
}
