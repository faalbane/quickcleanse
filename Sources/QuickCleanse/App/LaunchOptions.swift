/// What the app was started with. `--demo` itself is known to the shared code.
struct LaunchOptions: Equatable {
    var hasPro = false
    var section: Pane?

    init(_ arguments: [String]) {
        hasPro = arguments.contains("--pro")
        if let flag = arguments.firstIndex(of: "--section"), flag + 1 < arguments.count { section = Pane(argument: arguments[flag + 1]) }
    }
}
