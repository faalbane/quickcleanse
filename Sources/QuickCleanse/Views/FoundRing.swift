import SwiftUI

/// The ring of the app icon, with a colored part for each kind of finding.
struct FoundRing: View {
    struct Part: Identifiable {
        let scan: Scan
        let bytes: Int64
        var id: Scan { scan }
    }

    let parts: [Part]
    let isTurning: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAtEnd = false

    private static let width: CGFloat = 14
    /// Between two parts, as a share of the whole ring.
    private static let gap = 0.012

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.1), lineWidth: Self.width)
            ForEach(arcs, id: \.scan) { arc in
                Circle()
                    .trim(from: arc.start, to: arc.end)
                    .stroke(Look.color(of: arc.scan), style: StrokeStyle(lineWidth: Self.width))
                    .rotationEffect(.degrees(-90))
            }
            if isTurning, !reduceMotion {
                Circle()
                    .trim(from: 0, to: 0.16)
                    .stroke(AngularGradient(colors: [.clear, .white.opacity(0.85)], center: .center, startAngle: .zero, endAngle: .degrees(58)), style: StrokeStyle(lineWidth: Self.width))
                    .rotationEffect(.degrees(isAtEnd ? 360 : 0))
                    .animation(.linear(duration: 1.6).repeatForever(autoreverses: false), value: isAtEnd)
                    .onAppear { isAtEnd = true }
                    .onDisappear { isAtEnd = false }
            }
        }
        .padding(Self.width / 2)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: parts.map(\.bytes))
        .accessibilityHidden(true)
    }

    private var arcs: [(scan: Scan, start: Double, end: Double)] {
        let shown = parts.filter { $0.bytes > 0 }
        let total = Double(shown.reduce(0) { $0 + $1.bytes })
        let gap = shown.count > 1 ? Self.gap : 0
        var start = 0.0
        return shown.map { part in
            let share = Double(part.bytes) / total
            defer { start += share }
            return (part.scan, start + gap / 2, max(start + gap / 2, start + share - gap / 2))
        }
    }
}
