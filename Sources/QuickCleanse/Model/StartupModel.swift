import Foundation

/// The programs that macOS starts by itself.
@MainActor
final class StartupModel: ObservableObject {
    @Published private(set) var items: [StartupItem] = []
    @Published private(set) var isLoaded = false
    @Published private(set) var changing: StartupItem.ID?
    @Published private(set) var problem: (item: StartupItem.ID, text: String)?

    private let engine: any Engine

    init(engine: any Engine) { self.engine = engine }

    var broken: Int { items.filter(\.isProgramMissing).count }

    func load(_ choices: Choices) async {
        let found = await engine.startupItems(choices)
        guard !Task.isCancelled else { return }
        items = found
        isLoaded = true
    }

    /// Shows what macOS says afterwards, whether or not it worked.
    func set(_ item: StartupItem, on: Bool, _ choices: Choices, pro: Bool) async throws {
        guard changing == nil else { return }
        (changing, problem) = (item.id, nil)
        defer { changing = nil }
        do {
            try await engine.switchStartup(item, on: on, choices, pro: pro)
        } catch let error as ProRequired {
            throw error
        } catch {
            problem = (item.id, (error as? Refusal)?.text ?? error.localizedDescription)
        }
        await load(choices)
    }
}
