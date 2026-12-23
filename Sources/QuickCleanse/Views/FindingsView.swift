import SwiftUI

/// A section that scans: what was found, by kind, and one button that moves what is ticked.
struct FindingsView: View {
    let model: AppModel
    @ObservedObject var list: FindingList
    @ObservedObject var trash: TrashModel
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(spacing: 0) {
            if needsFolder {
                EmptyPage(symbol: "folder.badge.plus", title: "Choose where to look",
                          text: "QuickCleanse lists files of 100 MB or more in the folders you choose. \(Self.leftOut)") {
                    MainButton("Choose folders…") { model.addFolders(to: list) }
                }
            } else if list.groups.isEmpty, trash.work == nil, !trash.hasSomethingToSay {
                nothing
            } else {
                results
            }
            if !list.groups.isEmpty { bottomBar }
        }
    }

    private static let leftOut = "Photo, music and film libraries, hidden files and your Library folder are left out."

    private var needsFolder: Bool { list.scan == .largeFiles && preferences.choices.largeFileFolders.isEmpty }

    private var nothing: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                folders
                if list.phase == .done { FindingNotices(model: model, list: list) }
            }
            .padding(EdgeInsets(top: 20, leading: 20, bottom: 0, trailing: 20))
            reason
        }
    }

    /// Why there is nothing to see.
    @ViewBuilder private var reason: some View {
        switch list.phase {
        case .new:
            EmptyPage(symbol: list.scan.pane.symbol, title: "Not scanned yet", text: purpose) { MainButton("Scan") { model.scan(list) } }
        case .waiting:
            WaitingPage(text: "Waiting for the rest of the scan")
        case .scanning:
            WaitingPage(text: list.place.isEmpty ? "Looking" : "Looking at \(list.place)")
        case .stopped:
            EmptyPage(symbol: "hand.raised", title: "You stopped the scan", text: "Nothing was found up to that point.") { MainButton("Scan again") { model.scan(list) } }
        case .done:
            EmptyPage(symbol: "checkmark", title: list.scan == .largeFiles ? "No large files here" : "Nothing to clean up here",
                      text: list.scan == .largeFiles ? "QuickCleanse found no file of 100 MB or more. \(Self.leftOut)" : "QuickCleanse looked and found nothing that is worth removing.") {
                Button("Scan again") { model.scan(list) }.controlSize(.large)
            }
        }
    }

    private var purpose: String {
        switch list.scan {
        case .junk: return "Caches, logs, old crash reports and installers you no longer need. A scan only looks."
        case .developer: return "What Xcode and package managers can make or download again. A scan only looks."
        case .largeFiles: return "Files of 100 MB or more in the folders you chose. \(Self.leftOut) A scan only looks."
        }
    }

    private var results: some View {
        TrashScroll(trash: trash) {
            LazyVStack(alignment: .leading, spacing: 14) {
                header
                TrashCard(model: model, trash: trash)
                if list.phase == .stopped { Notice(symbol: "hand.raised", text: "You stopped the scan, so this list is not complete.") }
                FindingNotices(model: model, list: list)
                ForEach(list.groups) { FindingGroupView(model: model, list: list, group: $0) }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("\(Wording.size(list.bytes)) in \(Wording.count(list.findings.count, "item"))").font(.title2.weight(.semibold)).monospacedDigit()
                if list.isBusy {
                    ProgressView().controlSize(.small)
                    Text(list.place).foregroundStyle(Color.softText).lineLimit(1).truncationMode(.middle)
                }
                Spacer()
                if list.isBusy { Button("Stop", action: list.stop) } else { Button("Scan again") { model.scan(list) } }
            }
            folders
        }
    }

    @ViewBuilder private var folders: some View {
        if list.scan != .junk { FolderBar(model: model, list: list, choices: preferences.choices) }
    }

    private var bottomBar: some View {
        let ticked = list.tickedFindings
        let bytes = ticked.reduce(0) { $0 + $1.bytes }
        return HStack(spacing: 14) {
            Text(ticked.isEmpty ? "Nothing is ticked" : "\(ticked.count.formatted()) of \(list.findings.count.formatted()) ticked")
                .foregroundStyle(Color.softText)
                .monospacedDigit()
            Spacer()
            MainButton(Wording.move(ticked.count, bytes)) { model.moveTicked(in: list) }
                .disabled(ticked.isEmpty || list.isBusy || trash.work != nil)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

/// Folders that could not be looked into.
private struct FindingNotices: View {
    let model: AppModel
    @ObservedObject var list: FindingList

    var body: some View {
        ForEach(pages, id: \.self) { page in
            Notice(symbol: "lock", text: skipped(page), button: "Open \(page.title)") { model.desktop.open(page) }
        }
        ForEach(list.missing, id: \.self) { folder in
            Notice(symbol: "externaldrive", text: "\(folder.lastPathComponent) is not there now. Connect its disk and scan again, or take it off the list.", button: "Take off the list") {
                model.removeFolder(folder, from: list)
            }
        }
    }

    private var pages: [SettingsPage] {
        list.closed.map(\.page).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    private func skipped(_ page: SettingsPage) -> String {
        let folders = list.closed.filter { $0.page == page }.map(\.url.lastPathComponent)
        return folders.count == 1 ? "macOS did not let QuickCleanse look in \(folders[0])." : "macOS kept \(folders.count) folders closed, so they were skipped."
    }
}
