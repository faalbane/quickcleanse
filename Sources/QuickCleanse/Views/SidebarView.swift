import SwiftUI

/// The sections, and what was found in each.
struct SidebarView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var pro: ProAccess

    var body: some View {
        List(selection: Binding<Pane?>(get: { model.pane }, set: { if let pane = $0 { model.pane = pane } })) {
            row(.overview)
            section("Clean up", [.junk, .developer, .largeFiles])
            section("Manage", [.apps, .memory, .startup])
        }
        .listStyle(.sidebar)
        .listItemTint(.fixed(Look.accent))
        .safeAreaInset(edge: .bottom) {
            if !pro.isPro { ProOffer { model.isAskingForPro = true } }
        }
    }

    private func section(_ title: String, _ panes: [Pane]) -> some View {
        Section { ForEach(panes, content: row) } header: { Text(title).foregroundStyle(Color.softText) }
    }

    private func row(_ pane: Pane) -> some View { SidebarRow(pane: pane, model: model, isSelected: model.pane == pane, takesPro: pane.isPro && !pro.isPro) }
}

private struct SidebarRow: View {
    let pane: Pane
    let model: AppModel
    let isSelected: Bool
    let takesPro: Bool

    private var detail: Color { isSelected ? .primary : .softText }

    var body: some View {
        HStack {
            Label(pane.title, systemImage: pane.symbol)
            if takesPro {
                Text("Pro")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(detail)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .overlay(Capsule().strokeBorder(detail.opacity(0.6)))
            }
            Spacer(minLength: 4)
            badge.font(.callout).monospacedDigit().foregroundStyle(detail)
        }
        .accessibilityElement(children: .combine)
        .tag(pane)
    }

    @ViewBuilder private var badge: some View {
        switch pane {
        case .overview: EmptyView()
        case .junk: FoundBadge(list: model.junk)
        case .developer: FoundBadge(list: model.developer)
        case .largeFiles: FoundBadge(list: model.largeFiles)
        case .apps: AppsBadge(apps: model.apps)
        case .memory: MemoryBadge(numbers: model.numbers)
        case .startup: StartupBadge(startup: model.startup)
        }
    }
}

private struct FoundBadge: View {
    @ObservedObject var list: FindingList

    var body: some View {
        if list.phase == .scanning, list.groups.isEmpty {
            ProgressView().controlSize(.small).accessibilityLabel("Scanning")
        } else if list.bytes > 0 {
            Text(Wording.size(list.bytes))
        }
    }
}

private struct AppsBadge: View {
    @ObservedObject var apps: AppsModel
    var body: some View { if !apps.entries.isEmpty { Text(apps.entries.count.formatted()) } }
}

private struct MemoryBadge: View {
    @ObservedObject var numbers: LiveNumbers
    var body: some View { if let memory = numbers.health.memory { Text(memory.share.formatted(.percent.precision(.fractionLength(0)))) } }
}

private struct StartupBadge: View {
    @ObservedObject var startup: StartupModel
    var body: some View { if !startup.items.isEmpty { Text(startup.items.count.formatted()) } }
}

private struct ProOffer: View {
    let press: () -> Void

    var body: some View {
        Button(action: press) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 30, height: 30).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Get Pro").font(.callout.weight(.semibold)).foregroundStyle(.white)
                    Text("$29 once, no subscription").font(.caption).foregroundStyle(.white.opacity(0.78))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(Look.night, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(12)
    }
}
