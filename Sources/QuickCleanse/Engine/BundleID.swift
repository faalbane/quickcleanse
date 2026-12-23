import Foundation

/// Bundle IDs, compared the way macOS does: without regard to case.
enum BundleID {
    static let quickCleanse = "co.nextuptechnologies.quickcleanse"

    /// Also when something comes before it, as in "group.com.apple.notes".
    static func isApple(_ name: String) -> Bool {
        ".\(name.lowercased()).".contains(".com.apple.")
    }

    /// Whether a file in Library belongs to the app with this ID: the ID itself, or the ID, a dot and more.
    ///
    /// The ID comes from the app, so a sloppy one ("com.example") must not claim everything a company
    /// makes. Fewer than three parts only match themselves and the files macOS names after an app.
    static func owns(_ id: String, itemNamed item: String) -> Bool {
        let id = id.lowercased(), item = item.lowercased()
        let parts = partCount(of: id)
        guard parts >= 2 else { return false }
        guard item != id else { return true }
        guard item.hasPrefix(id + ".") else { return false }
        return parts >= 3 || ["plist", "savedstate", "binarycookies"].contains(item.dropFirst(id.count + 1))
    }

    /// Whether a folder is named after a bundle ID, as macOS does for caches.
    static func looksLikeOne(_ name: String) -> Bool { partCount(of: name) >= 3 }

    /// 0 when it is not a bundle ID at all.
    private static func partCount(of id: String) -> Int {
        let parts = id.split(separator: ".", omittingEmptySubsequences: false)
        return parts.allSatisfy { !$0.isEmpty && $0.allSatisfy(isAllowed) } ? parts.count : 0
    }

    private static func isAllowed(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character.isNumber || character == "-" || character == "_")
    }
}

/// An app. Its name is for people: it differs between languages, so only the ID is ever compared.
struct AppRef: Hashable, Codable, Sendable {
    static let xcode = AppRef(bundleID: "com.apple.dt.Xcode", name: "Xcode")

    let bundleID: String
    let name: String

    func isSame(as other: AppRef) -> Bool {
        bundleID.caseInsensitiveCompare(other.bundleID) == .orderedSame
    }
}
