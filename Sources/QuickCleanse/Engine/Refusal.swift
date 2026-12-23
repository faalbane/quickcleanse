import Foundation

/// Why something was left where it is.
enum Refusal: Error, Hashable, Sendable {
    case gone, link, replaced, changed, outside, otherDisk, locked, apple, itself
    case personal(String)
    case kept(String)
    case open(String)
    /// A program inside an app that did not quit when it was asked to.
    case helper(String)
    /// A folder with work in it that nothing makes again.
    case holds(String)
    case newDocuments
    case notAllowed(SettingsPage)
    case needsPassword
    case noTrash
    case appStayed
    case occupied
    case strayed
    case stopped
    case failed(String)

    var text: String {
        switch self {
        case .gone: return "It is no longer there."
        case .link: return "It is a link to something kept elsewhere."
        case .replaced: return "Something else has taken its place. Scan again to see it."
        case .changed: return "It has been used since the scan. Scan again to see it as it is now."
        case .outside: return "It is outside the folders QuickCleanse cleans."
        case .otherDisk: return "It is on another disk."
        case .locked: return "It is locked. If you want it gone, unlock it in Finder first."
        case .apple: return "It belongs to macOS."
        case .itself: return "It belongs to QuickCleanse, which is open."
        case .personal(let folder): return "It is in \(folder), which QuickCleanse leaves alone."
        case .kept(let name): return "\(name) is on your keep list."
        case .open(let app): return "\(app) is open. Quit it and try again."
        case .helper(let name): return "\(name) is a part of this app and did not quit. Quit it in Activity Monitor and try again."
        case .holds(let folder): return "It holds \(folder), which no app makes again. Scan again to see the folders beside it."
        case .newDocuments: return "It holds documents now that were not there before. Tick it again if it should go."
        case .notAllowed(let page): return "macOS did not allow it. Turn on QuickCleanse in \(page.title) and try again."
        case .needsPassword: return "Only an administrator can move it. Drag it to the Trash in Finder, which asks for your password."
        case .noTrash: return "This disk has no Trash, and QuickCleanse never deletes in one step."
        case .appStayed: return "The app itself could not be moved, so its files were left alone."
        case .occupied: return "There is a newer one in its place, so this one stays in the Trash."
        case .strayed: return "Something else had taken its place and is now in the Trash. Put it back in Finder."
        case .stopped: return "You stopped before its turn."
        case .failed(let message): return message
        }
    }
}

/// Pages of System Settings that QuickCleanse can open.
enum SettingsPage: String, Hashable, Sendable {
    case fullDiskAccess = "Privacy_AllFiles"
    case appManagement = "Privacy_AppBundles"
    case filesAndFolders = "Privacy_FilesAndFolders"

    var title: String {
        switch self {
        case .fullDiskAccess: return "Full Disk Access"
        case .appManagement: return "App Management"
        case .filesAndFolders: return "Files and Folders"
        }
    }

    var url: URL {
        URL(string: "x-apple.systempreferences:com.apple.preference.security?\(rawValue)")!
    }
}
