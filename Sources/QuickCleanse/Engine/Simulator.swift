import Foundation

struct Simulator: Equatable, Sendable {
    let udid: String
    let name: String

    /// Reads what `simctl list devices unavailable --json` prints.
    static func unavailable(in json: Data) throws -> [Simulator] {
        struct List: Decodable {
            struct Device: Decodable {
                let udid: String
                let name: String
                let isAvailable: Bool
            }
            let devices: [String: [Device]]
        }
        return try JSONDecoder().decode(List.self, from: json).devices
            .sorted { $0.key < $1.key }
            .flatMap(\.value)
            .filter { !$0.isAvailable }
            .map { Simulator(udid: $0.udid, name: $0.name) }
    }
}
