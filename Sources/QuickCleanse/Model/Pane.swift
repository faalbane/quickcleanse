/// The places in the sidebar.
enum Pane: String, CaseIterable, Identifiable {
    case overview, junk, developer, largeFiles, apps, memory, startup

    var id: Self { self }

    /// From the name after `--section`, such as "large-files".
    init?(argument: String) {
        let name = argument.lowercased().filter(\.isLetter)
        guard let pane = Self.allCases.first(where: { $0.rawValue.lowercased() == name }) else { return nil }
        self = pane
    }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .junk: return "Junk"
        case .developer: return "Developer"
        case .largeFiles: return "Large files"
        case .apps: return "Apps"
        case .memory: return "Memory"
        case .startup: return "Startup"
        }
    }

    var symbol: String {
        switch self {
        case .overview: return "circle.hexagongrid"
        case .junk: return "bubbles.and.sparkles"
        case .developer: return "hammer"
        case .largeFiles: return "externaldrive"
        case .apps: return "square.grid.2x2"
        case .memory: return "memorychip"
        case .startup: return "power"
        }
    }

    /// Looking is free everywhere. In these, changing something takes Pro.
    var isPro: Bool { self == .developer || self == .largeFiles || self == .startup }
}

extension Scan {
    var pane: Pane {
        switch self {
        case .junk: return .junk
        case .developer: return .developer
        case .largeFiles: return .largeFiles
        }
    }
}
