import Foundation

/// One thing that could go: where it is, what it takes up, and why it is safe to remove.
struct Finding: Identifiable, Hashable, Sendable {
    let url: URL
    let category: Category
    let name: String
    /// One sentence for the person: why it is safe, or why it is not ticked.
    var why = ""
    /// Space on disk. A file with several hard links counts once in a scan.
    var bytes: Int64 = 0
    var lastUsed: Date?
    /// The apps it belongs to.
    var owners: [AppRef] = []
    /// An owner was open during the scan. Ticking it anyway is the person's own choice.
    var isInUse = false
    /// Whether it starts out ticked.
    var isTicked = true

    let identity: FileIdentity
    var contents = Contents()

    var id: URL { url }
}

/// A cheap way to notice that something was added, removed or rewritten.
struct Contents: Hashable, Sendable {
    var items = 0
    var newest: Date?
}
