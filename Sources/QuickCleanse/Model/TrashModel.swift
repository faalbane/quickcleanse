import Foundation

/// What QuickCleanse moved to the Trash and is still there, so that it can go back or go for good. This
/// is remembered between launches.
@MainActor
final class TrashModel: ObservableObject {
    @Published private(set) var items: [TrashedItem]
    /// What the last action left alone, and why.
    @Published private(set) var skipped: [Skipped] = []
    /// What the last action did, when there is nothing in the Trash to show for it.
    @Published private(set) var news: String?
    /// What is going on now.
    @Published private(set) var work: String?

    private let engine: any Engine
    private let record: TrashRecord
    private var running: Task<Outcome, any Error>?

    init(engine: any Engine, defaults: UserDefaults) {
        self.engine = engine
        record = TrashRecord(defaults: defaults)
        items = record.items
    }

    var bytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    var hasSomethingToSay: Bool { !items.isEmpty || !skipped.isEmpty || news != nil }

    func move(_ findings: [Finding], _ choices: Choices, pro: Bool) async throws -> Outcome {
        try await perform("Moving \(Wording.count(findings.count, "item")) to the Trash") { [engine, record] in
            try await engine.moveToTrash(findings, choices, pro: pro, each: record.add)
        }
    }

    func uninstall(_ app: Finding, leftovers: [Finding], _ choices: Choices) async -> Outcome {
        let outcome = try? await perform("Moving \(app.name) to the Trash") { [engine, record] in
            await engine.uninstall(app, leftovers: leftovers, choices, each: record.add)
        }
        return outcome ?? Outcome()
    }

    func putBack() async -> Outcome {
        await removed(during: "Putting \(Wording.count(items.count, "item")) back", saying: { "\(Wording.count($0.done.count, "item")) put back where \($0.done.count == 1 ? "it was" : "they were")" }) {
            [engine, items, record] in await engine.putBack(items) { record.remove([$0.id]) }
        }
    }

    func deleteForGood() async -> Outcome {
        await removed(during: "Deleting \(Wording.count(items.count, "item"))", saying: { "\(Wording.size($0.bytes)) freed" }) {
            [engine, items, record] in await engine.deleteForGood(items) { record.remove([$0.id]) }
        }
    }

    /// Stops after the item it is working on.
    func stop() { running?.cancel() }

    /// For quitting: returns when the item it is working on is done and saved. No other one starts.
    func finish() async {
        stop()
        _ = await running?.result
    }

    /// Somebody may have emptied the Trash, or taken something out of it.
    func refresh() async {
        let asked = items
        guard work == nil, !asked.isEmpty else { return }
        let left = Set(await engine.stillInTrash(asked).map(\.id))
        drop(Set(asked.map(\.id)).subtracting(left))
    }

    /// Closes the message. What is in the Trash stays there, for the person to empty in Finder.
    func forget() {
        (skipped, news) = ([], nil)
        drop(Set(items.map(\.id)))
    }

    private func removed(during work: String, saying say: (Outcome) -> String, _ action: @escaping @Sendable () async -> Outcome) async -> Outcome {
        guard let outcome = try? await perform(work, action) else { return Outcome() }
        drop(Set(outcome.skipped.filter { $0.reason == .gone }.map(\.url)))
        (skipped, news) = (outcome.skipped.filter { $0.reason != .gone }, outcome.done.isEmpty ? nil : say(outcome))
        return outcome
    }

    private func perform(_ description: String, _ action: @escaping @Sendable () async throws -> Outcome) async throws -> Outcome {
        guard work == nil else { return Outcome() }
        work = description
        defer { (items, work, running) = (record.items, nil, nil) }
        let task = Task { try await action() }
        running = task
        let outcome = try await task.value
        (skipped, news) = (outcome.skipped, nil)
        return outcome
    }

    private func drop(_ ids: Set<TrashedItem.ID>) {
        guard !ids.isEmpty else { return }
        record.remove(ids)
        items = record.items
    }
}
