import SwiftUI

/// What the scans found together, and the button that starts them. Takes what height the cards below it leave.
struct FoundCard: View {
    @ObservedObject var model: AppModel
    @ObservedObject var junk: FindingList
    @ObservedObject var developer: FindingList
    @ObservedObject var largeFiles: FindingList

    private var lists: [FindingList] { [junk, developer, largeFiles] }
    private var bytes: Int64 { lists.reduce(0) { $0 + $1.bytes } }
    private var isScanning: Bool { lists.contains(where: \.isBusy) }
    private var isNew: Bool { lists.allSatisfy { $0.phase == .new } }

    var body: some View {
        HStack(spacing: 34) {
            ZStack {
                FoundRing(parts: lists.map { .init(scan: $0.scan, bytes: $0.bytes) }, isTurning: isScanning && model.isWindowVisible)
                if isNew {
                    Broom().fill(.white).padding(48)
                } else {
                    VStack(spacing: 0) {
                        Text(Wording.size(bytes)).font(.system(size: 38, weight: .semibold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                        Text("found").foregroundStyle(.white.opacity(0.75))
                    }
                    .padding(30)
                }
            }
            .frame(minWidth: 200, maxWidth: 256, minHeight: 200, maxHeight: 256)
            .aspectRatio(1, contentMode: .fit)
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.title.weight(.semibold))
                    Text(text).foregroundStyle(.white.opacity(0.78)).fixedSize(horizontal: false, vertical: true)
                }
                if !isNew {
                    VStack(spacing: 0) {
                        FoundRow(model: model, list: junk)
                        line
                        FoundRow(model: model, list: developer)
                        line
                        FoundRow(model: model, list: largeFiles)
                    }
                }
                HStack(spacing: 10) { buttons }.controlSize(.large)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
        .padding(30)
        .frame(maxHeight: 350)
        .background(Look.night, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .environment(\.colorScheme, .dark)
    }

    private var line: some View { Rectangle().fill(.white.opacity(0.1)).frame(height: 1) }

    @ViewBuilder private var buttons: some View {
        if isScanning {
            Button("Stop", action: model.stopScanning)
        } else if let first = lists.first(where: { $0.bytes > 0 }) {
            MainButton("Review") { model.pane = first.scan.pane }
            Button("Scan again", action: model.scanEverything)
        } else {
            MainButton(isNew ? "Scan" : "Scan again", press: model.scanEverything)
        }
    }

    private var title: String {
        if isScanning { return "Looking through your Mac" }
        if isNew { return "See what is filling up your Mac" }
        return bytes == 0 ? "Nothing to clean up" : "Here is what takes up space"
    }

    private var text: String {
        if isScanning { return lists.first { $0.phase == .scanning }.map { $0.place.isEmpty ? "Starting" : "Looking at \($0.place)" } ?? "Starting" }
        if isNew { return "A scan only looks. You choose what goes, and it goes to the Trash first." }
        if lists.contains(where: { $0.phase == .stopped }) { return "You stopped the scan, so there may be more." }
        if bytes == 0 { return "QuickCleanse found nothing that is worth removing." }
        let ticked = lists.flatMap(\.tickedFindings).reduce(0) { $0 + $1.bytes }
        return ticked == 0 ? "Nothing is ticked, because only you know what you still need." : "\(Wording.size(ticked)) of it is ticked, because it is safe to remove. The rest is up to you."
    }
}

private struct FoundRow: View {
    let model: AppModel
    @ObservedObject var list: FindingList

    var body: some View {
        Button { model.pane = list.scan.pane } label: {
            HStack(spacing: 10) {
                Circle().fill(Look.color(of: list.scan)).frame(width: 9, height: 9)
                Text(list.scan.pane.title)
                Spacer()
                Text(value).monospacedDigit().foregroundStyle(.white.opacity(0.85))
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.55))
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows what was found")
    }

    private var value: String {
        switch list.phase {
        case .new: return "Not scanned yet"
        case .waiting: return "Waiting"
        case .scanning where list.bytes == 0: return "Scanning"
        case .done where list.scan == .largeFiles && model.preferences.choices.largeFileFolders.isEmpty: return "Choose folders"
        case .done where list.bytes == 0: return "Nothing found"
        case .scanning, .stopped, .done: return Wording.size(list.bytes)
        }
    }
}
