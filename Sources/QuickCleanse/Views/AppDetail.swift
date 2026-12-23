import SwiftUI

/// One app: how large it is, what it leaves behind, and the button that uninstalls it.
struct AppDetail: View {
    @ObservedObject var model: AppModel
    @ObservedObject var apps: AppsModel
    @ObservedObject var trash: TrashModel
    let entry: AppEntry

    private var leftovers: [Finding] { apps.leftovers ?? [] }
    private var app: AppRef { entry.app.ref }

    var body: some View {
        VStack(spacing: 0) {
            TrashScroll(trash: trash) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        AppIcon(app: app, side: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.name).font(.title2.weight(.semibold))
                            Text([entry.app.version.map { "Version \($0)" }, Wording.size(entry.bytes)].compactMap { $0 }.joined(separator: ", ")).lineLimit(1).foregroundStyle(Color.softText)
                        }
                        .layoutPriority(1)
                        Spacer()
                        if apps.state != .gone { Button("Show in Finder") { model.showInFinder(entry.app.url) } }
                    }
                    TrashCard(model: model, trash: trash)
                    notice
                    if entry.finding != nil { found }
                }
            }
            if entry.finding != nil { bottomBar }
        }
        .task(id: "\(entry.id) \(model.isWindowVisible) \(apps.state == .gone)") {
            if model.isWindowVisible { await apps.watchChosen() }
        }
    }

    @ViewBuilder private var notice: some View {
        if apps.state == .gone {
            Notice(symbol: "tray", text: "\(app.name) is no longer in your Applications folder.\(leftovers.isEmpty ? "" : " The files below can go too.")")
        } else if apps.state == .open {
            Notice(symbol: "play.circle", text: "\(app.name) is open. Quit it before you uninstall it.", button: "Quit \(app.name)") {
                Task { await model.numbers.quit(app) }
            }
        } else if let refusal = entry.refusal {
            Notice(symbol: "lock", text: refusal == .needsPassword ? "\(refusal.text) Its leftovers can go after that." : refusal.text)
        }
    }

    @ViewBuilder private var found: some View {
        if apps.leftovers == nil {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Looking in your Library").foregroundStyle(Color.softText)
            }
        } else if leftovers.isEmpty {
            Text("\(app.name) has no leftovers that QuickCleanse can move. Folders that only have its name are not listed.").foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 10) {
                    CheckBox(mark: .init(apps.tickedLeftovers.count, of: leftovers.count), label: "All leftovers") {
                        apps.setTicked(apps.tickedLeftovers.count < leftovers.count, leftovers)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text("Leftovers").font(.headline)
                            Spacer()
                            Text(Wording.size(leftovers.reduce(0) { $0 + $1.bytes })).font(.headline).monospacedDigit()
                        }
                        Text(Category.leftover.explanation).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 3)
                }
                .padding(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 16))
                ForEach(leftovers) { LeftoverRow(model: model, apps: apps, finding: $0) }
            }
            .card(padding: 0)
        }
    }

    private var bottomBar: some View {
        let count = apps.tickedLeftovers.count, bytes = apps.tickedLeftovers.reduce(0) { $0 + $1.bytes }
        return HStack {
            Spacer()
            MainButton(apps.hasOnlyLeftovers ? Wording.move(count, of: "leftover", bytes) : Wording.uninstall(app.name, leftovers: count, entry.bytes + bytes)) {
                Task { await model.uninstallChosenApp() }
            }
            .disabled(!apps.canUninstall || trash.work != nil)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

private struct LeftoverRow: View {
    let model: AppModel
    @ObservedObject var apps: AppsModel
    let finding: Finding

    var body: some View {
        let isTicked = apps.ticked.contains(finding.id)
        VStack(spacing: 0) {
            Divider().padding(.leading, 46)
            HStack(spacing: 10) {
                CheckBox(mark: isTicked ? .on : .off, label: "\(finding.name), \(Wording.size(finding.bytes))") { apps.setTicked(!isTicked, [finding]) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(finding.name)
                    Text(Wording.path(finding.url, home: model.places.home)).font(.callout).foregroundStyle(Color.softText).lineLimit(1).truncationMode(.middle).help(finding.url.path)
                    if !finding.why.isEmpty { Text(finding.why).font(.callout).foregroundStyle(Look.caution) }
                }
                Spacer(minLength: 12)
                Text(Wording.size(finding.bytes)).monospacedDigit()
                IconButton(revealing: finding.url, finding.name, in: model)
            }
            .padding(EdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 10))
        }
    }
}
