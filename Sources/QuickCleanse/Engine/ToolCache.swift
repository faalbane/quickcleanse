/// Downloads and build results that developer tools keep, and fetch or make again when they need them.
struct ToolCache: Sendable {
    let name: String
    /// Below the home folder.
    let path: String

    static let all = [
        ToolCache(name: "Homebrew downloads", path: "Library/Caches/Homebrew"),
        ToolCache(name: "Swift packages", path: "Library/Caches/org.swift.swiftpm"),
        ToolCache(name: "CocoaPods", path: "Library/Caches/CocoaPods"),
        ToolCache(name: "npm", path: ".npm/_cacache"),
        ToolCache(name: "Yarn", path: "Library/Caches/Yarn"),
        ToolCache(name: "Yarn (newer versions)", path: ".yarn/berry/cache"),
        ToolCache(name: "pnpm store", path: "Library/pnpm/store"),
        ToolCache(name: "pnpm", path: "Library/Caches/pnpm"),
        ToolCache(name: "pip", path: "Library/Caches/pip"),
        ToolCache(name: "uv", path: ".cache/uv"),
        ToolCache(name: "Gradle", path: ".gradle/caches"),
        ToolCache(name: "Cargo registry", path: ".cargo/registry"),
        ToolCache(name: "Go builds", path: "Library/Caches/go-build"),
    ]
}
