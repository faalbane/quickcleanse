import Combine

/// Whether Pro is on: with a license key, or in the demo.
@MainActor
final class ProAccess: ObservableObject {
    let license: LicenseStore
    @Published private(set) var isPro: Bool

    init(license: LicenseStore, isIncluded: Bool = false) {
        self.license = license
        isPro = isIncluded || license.isPro
        license.$plan.map { isIncluded || $0 != nil }.assign(to: &$isPro)
    }
}
