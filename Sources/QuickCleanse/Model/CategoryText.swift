extension Category {
    var title: String {
        switch self {
        case .cache: return "Caches"
        case .log: return "Logs"
        case .crashReport: return "Crash reports"
        case .installer: return "Old installers"
        case .app: return "Apps"
        case .leftover: return "Leftovers"
        case .derivedData: return "Xcode builds"
        case .archive: return "Old archives"
        case .deviceSupport: return "Device support"
        case .simulator: return "Simulators that cannot start"
        case .toolCache: return "Package downloads"
        case .nodeModules: return "node_modules"
        case .largeFile: return "Files of 100 MB or more"
        case .launchAgent: return "Startup items"
        }
    }

    /// What it is, and what happens when it goes.
    var explanation: String {
        switch self {
        case .cache: return "Copies that apps keep to work faster. They make them again, so an app may be slower the first time."
        case .log: return "Notes that apps write while they run. Nothing changes when they are gone."
        case .crashReport: return "What macOS wrote down when an app stopped, more than 7 days ago. Nothing changes when they are gone."
        case .installer: return "Disk images and packages that have been in Downloads for more than 30 days. What they installed keeps working."
        case .app: return "Apps you installed. Your documents stay where they are."
        case .leftover: return "Settings and data in your Library that carry this app's ID. Folders that only have its name are not listed, so look in ~/Library/Application Support too."
        case .derivedData: return "What Xcode made from your code. The next build of a project takes longer, because it starts from nothing."
        case .archive: return "Builds you made to publish, more than 90 days ago. Without one, crash reports of that version cannot be read."
        case .deviceSupport: return "Copied from every iPhone, iPad or Watch you connected. Xcode copies it again the next time you connect one."
        case .simulator: return "Their version of the system was removed. The apps and data inside them go too."
        case .toolCache: return "Kept by package managers and compilers. They download or build it again when a project needs it."
        case .nodeModules: return "In projects nobody touched for 60 days. Install the packages again before you go back to one."
        case .largeFile: return "Only you know if you still need them, so nothing is ticked."
        case .launchAgent: return "Programs that macOS starts by itself when you log in."
        }
    }

    /// Goes before "3 weeks ago".
    var dateWord: String {
        switch self {
        case .largeFile, .app: return "Opened"
        case .installer: return "Added"
        case .crashReport, .archive: return "Made"
        case .cache, .log, .leftover, .derivedData, .deviceSupport, .simulator, .toolCache, .nodeModules, .launchAgent: return "Changed"
        }
    }

    var symbol: String {
        switch self {
        case .cache: return "tray.full"
        case .log: return "doc.plaintext"
        case .crashReport: return "exclamationmark.triangle"
        case .installer: return "shippingbox"
        case .app: return "app.dashed"
        case .leftover: return "folder"
        case .derivedData: return "hammer"
        case .archive: return "archivebox"
        case .deviceSupport: return "iphone"
        case .simulator: return "ipad.and.iphone"
        case .toolCache: return "arrow.down.circle"
        case .nodeModules: return "cube"
        case .largeFile: return "doc"
        case .launchAgent: return "power"
        }
    }
}
