#if !APPSTORE
import Combine
import CryptoKit
import Foundation

/// NextUp license keys: `NEXTUP-<PLAN>-XXXX-XXXX-CCCC`. The last group is a checksum of the others.
/// Checked on this Mac, with no network request.
enum License {
    enum Plan: String {
        case allAccess = "ALL"
        case team = "TEAM"
        case meetingLens = "LENS"
        case quickCleanse = "CLEAN"

        var title: String {
            switch self {
            case .allAccess: return "NextUp All-Access"
            case .team: return "NextUp Team"
            case .meetingLens: return "MeetingLens Pro"
            case .quickCleanse: return "QuickCleanse Pro"
            }
        }

        /// All-Access and Team keys open every app. The others open only their own.
        func unlocks(_ product: Plan) -> Bool {
            self == .allAccess || self == .team || self == product
        }
    }

    private static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    private static let salt = "NextUp-Mac-v1-2026"

    /// The plan a typed or pasted key is for, or nil when it is not a valid key.
    static func plan(of text: String) -> Plan? {
        let groups = normalize(text).split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        guard groups.count == 5, groups[0] == "NEXTUP", let plan = Plan(rawValue: groups[1]),
              groups[2...].allSatisfy({ $0.count == 4 && $0.allSatisfy(alphabet.contains) }),
              groups[4] == checksum(plan, groups[2], groups[3])
        else { return nil }
        return plan
    }

    /// Upper case, no spaces around it, and plain hyphens: macOS likes to turn those into dashes.
    static func normalize(_ text: String) -> String {
        let dashes: Set<Unicode.Scalar> = ["\u{2010}", "\u{2011}", "\u{2012}", "\u{2013}", "\u{2014}", "\u{2015}", "\u{2212}"]
        var out = String.UnicodeScalarView()
        for scalar in text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().unicodeScalars {
            out.append(dashes.contains(scalar) ? "-" : scalar)
        }
        return String(out)
    }

    private static func checksum(_ plan: Plan, _ a: String, _ b: String) -> String {
        let digest = SHA256.hash(data: Data("\(salt):\(plan.rawValue):\(a):\(b)".utf8))
        return String(digest.prefix(4).map { alphabet[Int($0) % alphabet.count] })
    }
}

/// Remembers the key for one paid app and says whether Pro is on.
final class LicenseStore: ObservableObject {
    @Published private(set) var plan: License.Plan?

    let product: License.Plan
    private let defaults: UserDefaults
    private static let defaultsKey = "nextupLicenseKey"

    init(product: License.Plan, defaults: UserDefaults = .standard) {
        self.product = product
        self.defaults = defaults
        plan = Self.accepted(defaults.string(forKey: Self.defaultsKey) ?? "", for: product)
    }

    var isPro: Bool { plan != nil }

    /// Returns false, and changes nothing, when the key is not valid for this app.
    @discardableResult
    func activate(_ text: String) -> Bool {
        guard let accepted = Self.accepted(text, for: product) else { return false }
        defaults.set(License.normalize(text), forKey: Self.defaultsKey)
        plan = accepted
        return true
    }

    func deactivate() {
        defaults.removeObject(forKey: Self.defaultsKey)
        plan = nil
    }

    private static func accepted(_ text: String, for product: License.Plan) -> License.Plan? {
        License.plan(of: text).flatMap { $0.unlocks(product) ? $0 : nil }
    }
}
#endif
