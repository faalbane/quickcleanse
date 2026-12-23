import Foundation

/// Turns something on the disk into a finding, unless the safety rules would never let it go. Nobody
/// should be offered something that is refused afterwards.
struct Appraiser {
    let rules: SafetyRules
    let openApps: [AppRef]
    private let usage = DiskUsage()

    init(rules: SafetyRules) {
        self.rules = rules
        openApps = rules.openApps.list()
    }

    func finding(at url: URL, _ category: Category, name: String, owners: [AppRef] = []) -> Finding? {
        try? appraise(url, category, name: name, owners: owners)
    }

    func appraise(_ url: URL, _ category: Category, name: String, owners: [AppRef] = []) throws(Refusal) -> Finding {
        let facts: FileFacts
        do { facts = try FileFacts(at: url) } catch { throw Refusal(error) }
        var finding = Finding(url: url, category: category, name: name, owners: owners, identity: facts.identity)
        finding.isInUse = owners.contains { owner in openApps.contains(where: owner.isSame) }
        do throws(Refusal) { try rules.check(finding, facts) } catch {
            // The app may have quit by the time the person decides.
            guard case .open = error else { throw error }
        }
        let measured = usage.measure(url)
        guard !Task.isCancelled else { throw .stopped }
        guard !measured.holdsAnotherDisk else { throw .otherDisk }
        finding.bytes = measured.bytes
        finding.contents = measured.contents
        finding.lastUsed = measured.contents.newest
        return finding
    }
}

extension Finding {
    /// Says why this one is safe, and unticks it when it may be in use.
    mutating func explain(_ whySafe: String, now: Date, restDays: Double) {
        let isRecent = lastUsed.map { now.timeIntervalSince($0) < restDays * .day } ?? false
        isTicked = !isInUse && !isRecent
        if isInUse, let app = owners.first {
            why = "\(app.name) is open and may be using this, so it is not ticked."
        } else if isRecent {
            why = restDays > 1 ? "Used in the last \(Int(restDays)) days, so it is not ticked." : "Used in the last day, so it is not ticked."
        } else {
            why = whySafe
        }
    }
}

extension TimeInterval {
    static let day: TimeInterval = 86_400
}
