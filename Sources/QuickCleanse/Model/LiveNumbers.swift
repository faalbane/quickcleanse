import Foundation

/// Numbers that change by themselves. They are only read while somebody is looking at them.
@MainActor
final class LiveNumbers: ObservableObject {
    @Published private(set) var health = Health()
    @Published private(set) var memory: [AppMemory] = []

    private static let pause: UInt64 = 3_000_000_000
    private let engine: any Engine

    init(engine: any Engine) { self.engine = engine }

    func refreshHealth() async { health = await engine.health() }

    /// Until the task it runs in is cancelled, which SwiftUI does when the view goes away.
    func watchHealth() async {
        while !Task.isCancelled {
            await refreshHealth()
            try? await Task.sleep(nanoseconds: Self.pause)
        }
    }

    func watchMemory() async {
        while !Task.isCancelled {
            memory = await engine.memory()
            await refreshHealth()
            try? await Task.sleep(nanoseconds: Self.pause)
        }
    }

    func quit(_ app: AppRef) async { await engine.quit(app) }
}
