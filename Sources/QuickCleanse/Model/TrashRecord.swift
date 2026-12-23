import Foundation

/// The list of what QuickCleanse moved to the Trash, kept for the next launch. Every change is saved
/// before the next item moves, on whatever thread that happens: a crash must not cost the way back.
final class TrashRecord: @unchecked Sendable {
    private static let key = "inTrash"
    private let lock = NSLock()
    private let defaults: UserDefaults
    private var list: [TrashedItem]

    init(defaults: UserDefaults) {
        self.defaults = defaults
        list = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode([TrashedItem].self, from: $0) } ?? []
    }

    var items: [TrashedItem] { lock.withLock { list } }

    func add(_ item: TrashedItem) { change { $0.append(item) } }

    func remove(_ ids: Set<TrashedItem.ID>) { change { $0.removeAll { ids.contains($0.id) } } }

    private func change(_ edit: (inout [TrashedItem]) -> Void) {
        lock.withLock {
            edit(&list)
            defaults.set(list.isEmpty ? nil : try? JSONEncoder().encode(list), forKey: Self.key)
        }
    }
}
