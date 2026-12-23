import SwiftUI

/// One line about something that needs attention, with the button that deals with it.
struct Notice: View {
    var symbol = "info.circle"
    let text: String
    var button: String?
    var press: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(Look.caution).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            if let button { Button(button, action: press) }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Look.caution.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// A page with nothing in it yet: what it is for, and the next step.
struct EmptyPage<Extra: View>: View {
    let symbol: String
    let title: String
    let text: String
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Look.ring)
                .frame(width: 84, height: 84)
                .background(Look.night, in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(title).font(.title2.weight(.semibold))
                Text(text)
                    .foregroundStyle(Color.softText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 420)
            }
            extra()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// What a page shows until its first result is there.
struct WaitingPage: View {
    let text: String

    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text(text).foregroundStyle(Color.softText).lineLimit(1).truncationMode(.middle)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// The one button a page is about.
struct MainButton: View {
    let title: String
    let press: () -> Void

    init(_ title: String, press: @escaping () -> Void) {
        self.title = title
        self.press = press
    }

    var body: some View {
        Button(action: press) { Text(title).monospacedDigit().padding(.horizontal, 6) }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Look.action)
    }
}
