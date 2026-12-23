import Foundation

/// Folders that Finder shows as one file. Taking a file out of one would break it.
enum Package {
    /// Years of photos, music and film, and the backups of Time Machine. QuickCleanse does not even offer them.
    private static let irreplaceable: Set = [
        "photoslibrary", "photolibrary", "migratedphotolibrary", "aplibrary", "musiclibrary", "tvlibrary", "imovielibrary", "theater",
        "backupbundle", "backupdb",
    ]
    private static let known: Set = [
        "app", "bundle", "framework", "fcpbundle", "logicx", "band", "sparsebundle", "utm", "pvm", "vmwarevm", "xcarchive", "rtfd",
    ]

    /// macOS knows the kinds that installed apps declare.
    static func isPackage(_ folder: URL) -> Bool {
        let kind = folder.pathExtension.lowercased()
        guard !kind.isEmpty else { return false }
        return known.contains(kind) || irreplaceable.contains(kind)
            || (try? folder.resourceValues(forKeys: [.isPackageKey]))?.isPackage == true
    }

    static func isIrreplaceable(_ name: String) -> Bool {
        irreplaceable.contains(URL(fileURLWithPath: name).pathExtension.lowercased())
    }
}
