#if !APPSTORE
import SwiftUI

/// Buy, enter or remove a license key.
struct LicenseSection: View {
    @ObservedObject var license: LicenseStore
    @State private var entry = ""
    @State private var rejected = false

    var body: some View {
        if let plan = license.plan {
            HStack {
                Label("\(plan.title) is active", systemImage: "checkmark.seal.fill")
                Spacer()
                Button("Remove key", action: license.deactivate).buttonStyle(.link)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    TextField("License key", text: $entry, prompt: Text("NEXTUP-ALL-XXXX-XXXX-XXXX"))
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .accessibilityLabel("License key")
                        .onSubmit(activate)
                    Button("Activate", action: activate).disabled(entry.isEmpty)
                }
                if rejected { ProblemText("That key does not work for this app. Check for a missing letter.") }
                Link("Get \(license.product.title)", destination: NextUp.pricing).font(.caption)
            }
        }
    }

    private func activate() {
        rejected = !license.activate(entry)
        if !rejected { entry = "" }
    }
}
#endif
