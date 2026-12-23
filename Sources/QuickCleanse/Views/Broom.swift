import SwiftUI

/// The broom of the app icon, for places where the icon itself does not fit.
struct Broom: Shape {
    /// Thicker, so that it can still be read in the menu bar.
    var isBold = false

    func path(in rect: CGRect) -> Path {
        let handle = CGSize(width: isBold ? 84 : 50, height: 330)
        let collar = CGSize(width: isBold ? 230 : 168, height: isBold ? 80 : 58)
        let head = CGSize(width: isBold ? 400 : 310, height: isBold ? 280 : 236)
        let gap: CGFloat = isBold ? 34 : 16
        let height = handle.height + collar.height + gap + head.height

        var path = Path()
        var top = -height / 2
        path.addRoundedRect(in: CGRect(x: -handle.width / 2, y: top, width: handle.width, height: handle.height + 10), cornerSize: CGSize(width: handle.width / 2, height: handle.width / 2))
        top += handle.height
        path.addRoundedRect(in: CGRect(x: -collar.width / 2, y: top, width: collar.width, height: collar.height), cornerSize: CGSize(width: 16, height: 16))
        top += collar.height + gap
        path.addPath(Self.bristles(CGRect(x: -head.width / 2, y: top, width: head.width, height: head.height)))

        // Leaning to the right, the whole broom fits a square of this size.
        let scale = min(rect.width, rect.height) / (height * 0.98)
        return path.applying(CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: scale, y: scale).rotated(by: 38 * .pi / 180))
    }

    /// Narrow at the top, wide and slightly rounded at the bottom.
    private static func bristles(_ area: CGRect) -> Path {
        var path = Path()
        let shoulder = area.width * 0.27, waist = area.width * 0.33, hem = area.maxY - area.height * 0.1
        path.move(to: CGPoint(x: area.midX - shoulder, y: area.minY))
        path.addLine(to: CGPoint(x: area.midX + shoulder, y: area.minY))
        path.addQuadCurve(to: CGPoint(x: area.maxX, y: hem), control: CGPoint(x: area.midX + waist, y: area.midY))
        path.addQuadCurve(to: CGPoint(x: area.minX, y: hem), control: CGPoint(x: area.midX, y: area.maxY + area.height * 0.1))
        path.addQuadCurve(to: CGPoint(x: area.midX - shoulder, y: area.minY), control: CGPoint(x: area.midX - waist, y: area.midY))
        path.closeSubpath()
        return path
    }
}

/// The ring of the app icon, half of it already swept.
struct SweptRing: View {
    let width: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(Look.ring.opacity(0.25), lineWidth: width)
            Circle().trim(from: 0, to: 0.455).stroke(Look.ring, style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-48))
        }
        .padding(width / 2)
    }
}
