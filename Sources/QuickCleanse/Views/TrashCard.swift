import SwiftUI

/// What is in the Trash because of QuickCleanse: put it back, or delete it for good.
struct TrashCard: View {
    let model: AppModel
    @ObservedObject var trash: TrashModel
    @State private var isAsking = false

    var body: some View {
        if let work = trash.work {
            HStack(spacing: 12) {
                ProgressView().controlSize(.small)
                Text(work)
                Spacer()
                Button("Stop", action: trash.stop)
            }
            .card(padding: 14)
        } else if trash.hasSomethingToSay {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    SymbolTile(symbol: trash.items.isEmpty ? (trash.news == nil ? "hand.raised.fill" : "checkmark") : "trash", side: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.headline)
                        if let text { Text(text).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true) }
                    }
                    Spacer(minLength: 8)
                    if !trash.items.isEmpty {
                        Button("Put back") { Task { await model.putBack() } }
                        Button("Delete these for good…") { isAsking = true }
                    }
                    Button { trash.forget() } label: { Image(systemName: "xmark").font(.caption.weight(.semibold)).padding(5).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Close")
                        .help(trash.items.isEmpty ? "Close" : "Close. They stay in the Trash.")
                }
                if !trash.skipped.isEmpty { SkippedItems(model: model, skipped: trash.skipped) }
            }
            .card(padding: 14)
            .confirmationDialog("Delete \(Wording.count(trash.items.count, "item")) for good?", isPresented: $isAsking) {
                Button("Delete for good", role: .destructive) { Task { await model.deleteForGood() } }
            } message: {
                Text("This frees \(Wording.size(trash.bytes)). You cannot undo it. Other things in the Trash stay there.")
            }
        }
    }

    private var title: String {
        if !trash.items.isEmpty { return "\(Wording.size(trash.bytes)) is in the Trash" }
        return trash.news ?? "Nothing was moved"
    }

    private var text: String? {
        guard !trash.items.isEmpty else { return trash.news == nil ? nil : trash.skipped.isEmpty ? nil : "Not everything could be done." }
        return "\(Wording.count(trash.items.count, "item")) from QuickCleanse. The space is free once you delete \(trash.items.count == 1 ? "it" : "them")."
    }
}

/// A page that scrolls up to its Trash card as soon as something happens there.
struct TrashScroll<Content: View>: View {
    @ObservedObject var trash: TrashModel
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollViewReader { page in
            ScrollView { content().padding(20).id(0) }
                .onChange(of: trash.work) { if $0 != nil { page.scrollTo(0, anchor: .top) } }
        }
    }
}

/// What was left alone, and why.
private struct SkippedItems: View {
    let model: AppModel
    let skipped: [Skipped]
    @State private var isOpen = false

    private static let few = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Text("\(Wording.count(skipped.count, "item")) left alone").font(.subheadline.weight(.semibold))
            ForEach(isOpen ? skipped : Array(skipped.prefix(Self.few))) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.name).lineLimit(1).truncationMode(.middle).frame(maxWidth: 220, alignment: .leading)
                    Text(item.reason.text).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .font(.callout)
            }
            HStack(spacing: 10) {
                if skipped.count > Self.few { Button(isOpen ? "Show fewer" : "Show all \(skipped.count)") { isOpen.toggle() } }
                ForEach(pages, id: \.self) { page in Button("Open \(page.title)") { model.desktop.open(page) } }
                if !pages.isEmpty { Button("Open the Trash", action: model.desktop.openTrash) }
            }
        }
    }

    private var pages: [SettingsPage] {
        var pages: [SettingsPage] = []
        for case .notAllowed(let page) in skipped.map(\.reason) where !pages.contains(page) { pages.append(page) }
        return pages
    }
}
