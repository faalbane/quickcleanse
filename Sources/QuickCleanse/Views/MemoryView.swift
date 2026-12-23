import SwiftUI

/// What the open apps take up. Quitting one is the only thing that gives memory back, so that is all it offers.
struct MemoryView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var numbers: LiveNumbers

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let memory = numbers.health.memory { summary(memory) }
                if numbers.memory.isEmpty {
                    WaitingPage(text: "Adding up your open apps").frame(height: 260)
                } else {
                    VStack(spacing: 0) {
                        ForEach(numbers.memory) { app in
                            if app != numbers.memory.first { Divider().padding(.leading, 56) }
                            MemoryRow(app: app, largest: numbers.memory[0].bytes, isKept: isKept(app)) { quit in Task { await numbers.quit(quit) } }
                        }
                    }
                    .card(padding: 0)
                }
            }
            .padding(20)
        }
        .task(id: model.isWindowVisible) {
            if model.isWindowVisible { await numbers.watchMemory() }
        }
    }

    private func summary(_ memory: MemoryUse) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(Wording.memory(memory.used)) of \(Wording.memory(memory.total)) in use").font(.title2.weight(.semibold)).monospacedDigit()
                Spacer()
                PressureLabel(pressure: memory.pressure)
            }
            MeterBar(share: memory.share, color: memory.pressure == .normal ? Look.color(of: .junk) : memory.pressure.color)
            Text("A full memory is normal on a Mac: macOS fills it with things you may need next, and clears them out by itself. It is only worth quitting an app when the pressure is high.")
                .foregroundStyle(Color.softText)
                .fixedSize(horizontal: false, vertical: true)
            if memory.swap > 0 {
                Text("\(Wording.memory(memory.swap)) was moved to the disk to make room.").foregroundStyle(Color.softText)
            }
        }
        .card()
    }

    private func isKept(_ app: AppMemory) -> Bool {
        app.app.map { model.preferences.choices.keep.app(among: [$0]) != nil } ?? false
    }
}

struct PressureLabel: View {
    let pressure: MemoryUse.Pressure

    var body: some View {
        Label("Pressure is \(pressure.name)", systemImage: pressure == .normal ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .foregroundStyle(pressure.color)
    }
}

extension MemoryUse.Pressure {
    var color: Color {
        switch self {
        case .normal: return Look.accent
        case .high: return Look.caution
        case .critical: return Look.trouble
        }
    }
}

struct MeterBar: View {
    let share: Double
    var color = Look.color(of: .junk)
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { area in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(color).frame(width: max(height, area.size.width * min(1, max(0, share))))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

private struct MemoryRow: View {
    let app: AppMemory
    let largest: Int64
    let isKept: Bool
    let quit: (AppRef) -> Void

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(app: app.app, symbol: "globe", side: 32)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(app.name).lineLimit(1)
                    if app.processes > 1 { Text("\(app.processes) processes").font(.callout).foregroundStyle(Color.softText) }
                    Spacer()
                    Text(Wording.memory(app.bytes)).monospacedDigit()
                }
                MeterBar(share: Double(app.bytes) / Double(max(1, largest)), height: 4)
            }
            Group {
                if let ref = app.app, !isKept {
                    Button("Quit") { quit(ref) }.accessibilityLabel("Quit \(app.name)").help("Asks \(app.name) to quit. It can still ask you to save.")
                } else {
                    Text(isKept ? "On keep list" : "").font(.callout).foregroundStyle(Color.softText)
                }
            }
            .frame(width: 88, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}
