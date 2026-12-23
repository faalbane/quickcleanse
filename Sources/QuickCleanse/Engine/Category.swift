/// What kind of thing was found. It decides where such a thing may be, and so what may be removed.
enum Category: String, Codable, CaseIterable, Sendable {
    case cache, log, crashReport, installer
    case app, leftover
    case derivedData, archive, deviceSupport, simulator, toolCache, nodeModules
    case largeFile
    case launchAgent

    var needsPro: Bool {
        switch self {
        case .cache, .log, .crashReport, .installer, .app, .leftover: return false
        case .derivedData, .archive, .deviceSupport, .simulator, .toolCache, .nodeModules, .largeFile, .launchAgent: return true
        }
    }
}
