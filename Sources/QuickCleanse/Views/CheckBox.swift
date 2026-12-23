import SwiftUI

/// A check box for one item, or for a group of which only some are ticked.
struct CheckBox: View {
    enum Mark: Equatable {
        case off, some, on

        init(_ ticked: Int, of total: Int) { self = ticked == 0 ? .off : ticked == total ? .on : .some }
    }

    let mark: Mark
    let label: String
    let press: () -> Void

    private static let shape = RoundedRectangle(cornerRadius: 4.5, style: .continuous)

    var body: some View {
        Button(action: press) {
            Self.shape
                .fill(mark == .off ? Color(nsColor: .textBackgroundColor) : Look.action)
                .overlay { if mark == .off { Self.shape.strokeBorder(Color(nsColor: .tertiaryLabelColor)) } }
                .overlay {
                    if mark != .off {
                        Image(systemName: mark == .on ? "checkmark" : "minus").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.white)
                    }
                }
                .frame(width: 16, height: 16)
                .padding(4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(mark == .on ? "Ticked" : mark == .off ? "Not ticked" : "Partly ticked")
    }
}
