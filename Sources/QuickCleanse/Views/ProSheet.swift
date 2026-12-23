import SwiftUI

/// Comes up when something that takes Pro is about to change. Scanning never brings it up.
struct ProSheet: View {
    @ObservedObject var pro: ProAccess
    @Environment(\.dismiss) private var dismiss
    @State private var hasKey = false

    private static let points: [(Pane, String)] = [
        (.developer, "Xcode builds, package downloads and forgotten node_modules"),
        (.largeFiles, "Files of 100 MB or more in the folders you choose"),
        (.startup, "Switch off or remove what starts by itself"),
    ]

    var body: some View {
        VStack(spacing: 20) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 84, height: 84).accessibilityHidden(true)
            VStack(spacing: 6) {
                Text("Pro cleans this up.").font(.title2.weight(.semibold))
                Text("$29 once, no subscription.").font(.title3).foregroundStyle(Color.softText)
            }
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Self.points, id: \.0) { pane, text in
                    HStack(spacing: 12) {
                        SymbolTile(symbol: pane.symbol)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(pane.title).font(.headline)
                            Text(text).font(.callout).foregroundStyle(Color.softText)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if hasKey {
                LicenseSection(license: pro.license)
            } else {
                Text("Scanning, and everything in Junk, Apps and Memory, stays free.").font(.callout).foregroundStyle(Color.softText)
            }
            HStack {
                Button("Not now", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                if !hasKey { Button("I have a key") { hasKey = true } }
                Link(destination: NextUp.pricing) { Text("Buy Pro").padding(.horizontal, 8) }
                    .buttonStyle(.borderedProminent)
                    .tint(Look.action)
            }
            .controlSize(.large)
        }
        .padding(28)
        .frame(width: 440)
        .onChange(of: pro.isPro) { if $0 { dismiss() } }
    }
}
