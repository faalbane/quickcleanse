import Foundation

/// Numbers and buttons in words.
enum Wording {
    static func size(_ bytes: Int64, locale: Locale = .current) -> String {
        bytes.formatted(.byteCount(style: .file, spellsOutZero: false).locale(locale))
    }

    /// Memory comes in other units than disks: 16 GB of it are 17.18 GB on a disk.
    static func memory(_ bytes: Int64, locale: Locale = .current) -> String {
        bytes.formatted(.byteCount(style: .memory, spellsOutZero: false).locale(locale))
    }

    static func count(_ number: Int, _ one: String, _ many: String? = nil) -> String {
        number == 1 ? "1 \(one)" : "\(number.formatted()) \(many ?? one + "s")"
    }

    /// Says exactly what the button will do.
    static func move(_ count: Int, of item: String = "item", _ bytes: Int64, locale: Locale = .current) -> String {
        count == 0 ? "Move to Trash" : "Move \(self.count(count, item)) (\(size(bytes, locale: locale))) to Trash"
    }

    static func uninstall(_ app: String, leftovers: Int, _ bytes: Int64, locale: Locale = .current) -> String {
        let files = leftovers == 0 ? "" : " and \(count(leftovers, "leftover"))"
        return "Move \(app)\(files) (\(size(bytes, locale: locale))) to Trash"
    }

    /// "today", "yesterday", "3 weeks ago". In English, like the words around it.
    static func ago(_ date: Date, now: Date = Date()) -> String {
        let style = RelativeDateTimeFormatter()
        style.locale = Locale(identifier: "en_US")
        style.dateTimeStyle = .named
        // Days are counted at midnight, so that something of last night is from yesterday.
        let calendar = Calendar.current
        let days = max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0)
        switch days {
        case ..<14: return style.localizedString(from: DateComponents(day: -days))
        case ..<60: return style.localizedString(from: DateComponents(weekOfMonth: -days / 7))
        case ..<730: return style.localizedString(from: DateComponents(month: -days / 30))
        default: return style.localizedString(from: DateComponents(year: -days / 365))
        }
    }

    /// A path the way people write it, with ~ for the home folder.
    static func path(_ url: URL, home: URL) -> String {
        guard let depth = Paths.depth(of: url.path, below: home.path) else { return url.path }
        return "~/" + Paths.parts(url.path).suffix(depth).joined(separator: "/")
    }
}
