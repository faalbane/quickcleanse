import SwiftUI

/// Everything of one kind, with what it is and what happens when it goes.
struct FindingGroupView: View {
    let model: AppModel
    @ObservedObject var list: FindingList
    let group: FindingList.Group

    private var ticked: Int { group.findings.filter(list.isTicked).count }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                CheckBox(mark: .init(ticked, of: group.findings.count), label: "All \(group.category.title)") {
                    list.setTicked(ticked < group.findings.count, group.findings)
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(group.category.title).font(.headline)
                        Text(group.findings.count.formatted()).foregroundStyle(Color.softText).monospacedDigit()
                        Spacer()
                        Text(Wording.size(group.bytes)).font(.headline).monospacedDigit()
                    }
                    Text(group.category.explanation).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 3)
            }
            .padding(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 16))
            LazyVStack(spacing: 0) {
                ForEach(group.findings) { finding in
                    Divider().padding(.leading, 46)
                    FindingRow(model: model, finding: finding, isTicked: list.isTicked(finding)) { list.setTicked($0, [finding]) }
                }
            }
        }
        .card(padding: 0)
    }
}

/// One item: tick it, look at it in Finder, or keep it forever.
struct FindingRow: View {
    let model: AppModel
    let finding: Finding
    let isTicked: Bool
    let setTicked: (Bool) -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            CheckBox(mark: isTicked ? .on : .off, label: "\(finding.name), \(Wording.size(finding.bytes))") { setTicked(!isTicked) }
            FindingIcon(finding: finding)
            VStack(alignment: .leading, spacing: 1) {
                Text(finding.name).lineLimit(1).truncationMode(.middle)
                Text(finding.why.isEmpty ? place : finding.why).font(.callout).foregroundStyle(Color.softText).lineLimit(2)
            }
            .help(finding.url.path)
            Spacer(minLength: 12)
            Text(date).font(.callout).foregroundStyle(Color.softText).lineLimit(1)
            Text(Wording.size(finding.bytes)).monospacedDigit().frame(width: 78, alignment: .trailing)
            if finding.category == .largeFile { IconButton(symbol: "eye", title: "Quick Look", item: finding.name) { model.preview(finding.url) } }
            IconButton(revealing: finding.url, finding.name, in: model)
        }
        .padding(EdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 10))
        .background(isHovered ? Color.primary.opacity(0.04) : .clear)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .contextMenu {
            Button("Show in Finder") { model.showInFinder(finding.url) }
            ForEach(finding.owners, id: \.self) { app in Button("Always keep what belongs to \(app.name)") { model.keep(app) } }
            Button("Always keep this") { model.keep(finding.url) }
        }
    }

    private var place: String { Wording.path(finding.url.deletingLastPathComponent(), home: model.places.home) }

    private var date: String { finding.lastUsed.map { "\(finding.category.dateWord) \(Wording.ago($0))" } ?? "No date known" }
}
