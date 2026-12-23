import SwiftUI

/// The startup disk, and what of it was found.
struct DiskCard: View {
    @ObservedObject var numbers: LiveNumbers
    @ObservedObject var junk: FindingList
    @ObservedObject var developer: FindingList
    @ObservedObject var largeFiles: FindingList

    var body: some View {
        if let disk = numbers.health.disk {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Label(disk.name, systemImage: "internaldrive").font(.headline)
                    Spacer()
                    Text("\(Wording.size(disk.available)) free of \(Wording.size(disk.total))").monospacedDigit().foregroundStyle(Color.softText)
                }
                DiskBar(used: disk.used, found: junk.bytes + developer.bytes + largeFiles.bytes, total: disk.total)
            }
            .card()
            .accessibilityElement(children: .combine)
        }
    }
}

/// How full the disk is, and how much of that was found.
private struct DiskBar: View {
    let used: Int64
    let found: Int64
    let total: Int64

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { area in
                let point = area.size.width / CGFloat(max(1, total))
                HStack(spacing: 2) {
                    Rectangle().fill(Color(light: 0x5D6673, dark: 0x9AA3B2)).frame(width: CGFloat(max(0, used - found)) * point)
                    if found > 0 { Rectangle().fill(Look.color(of: .junk)).frame(width: max(3, CGFloat(min(found, used)) * point)) }
                    Rectangle().fill(.quaternary)
                }
            }
            .frame(height: 14)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            HStack(spacing: 18) {
                key(Color(light: 0x5D6673, dark: 0x9AA3B2), "Used", used - min(found, used))
                if found > 0 { key(Look.color(of: .junk), "Found by QuickCleanse", found) }
                key(Color(nsColor: .quaternaryLabelColor), "Free", total - used)
            }
            .font(.callout)
        }
    }

    private func key(_ color: Color, _ name: String, _ bytes: Int64) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(name).foregroundStyle(Color.softText)
            Text(Wording.size(bytes)).monospacedDigit()
        }
    }
}
