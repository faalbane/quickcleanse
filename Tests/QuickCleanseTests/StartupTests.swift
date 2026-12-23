import Foundation
import Testing
@testable import QuickCleanse

@Suite struct StartupTests {
    let mac: MadeUpMac
    let program: URL

    init() throws {
        mac = try MadeUpMac()
        program = try mac.app("Compass", id: "com.example.compass").appendingPathComponent("Contents/MacOS/Compass")
        try mac.launchAgent("com.example.compass.helper", program: program.path)
        try mac.launchAgent("com.example.gone", program: mac.root.appendingPathComponent("Applications/Gone.app/Contents/MacOS/Gone").path)
    }

    private func items(_ choices: Choices = Choices()) -> [StartupItem] {
        StartupScanner(places: mac.places, rules: mac.rules(choices), agents: mac.agents).items()
    }

    private func item(_ label: String, _ choices: Choices = Choices()) throws -> StartupItem {
        try #require(items(choices).first { $0.label == label })
    }

    // MARK: Finding

    @Test func namesAnItemAfterItsAppAndMarksOneWhoseProgramIsGone() throws {
        #expect(items().map(\.name) == ["Compass", "Gone"])
        #expect(items().map(\.isProgramMissing) == [false, true])
        #expect(items().allSatisfy { $0.isOn && $0.canSwitch && $0.finding?.category == .launchAgent })
    }

    @Test func aProgramOnADiskThatIsNotConnectedIsNotCalledGone() throws {
        try mac.launchAgent("com.example.away", program: mac.places.volumes.appendingPathComponent("Media/tool").path)
        #expect(try !item("com.example.away").isProgramMissing)
        try FileManager.default.createDirectory(at: mac.places.volumes.appendingPathComponent("Media"), withIntermediateDirectories: true)
        #expect(try item("com.example.away").isProgramMissing)
    }

    @Test func itemsForEveryoneAreShownButNotChanged() throws {
        try mac.launchAgent("com.example.shared", program: "/bin/sh", in: mac.places.sharedLibrary.appendingPathComponent("LaunchAgents"))
        try mac.launchAgent("com.example.service", program: "/bin/sh", in: mac.places.sharedLibrary.appendingPathComponent("LaunchDaemons"))
        for (label, place) in [("com.example.shared", StartupItem.Place.everyone), ("com.example.service", .service)] {
            let shown = try item(label)
            #expect(shown.place == place && !shown.canSwitch && shown.finding == nil)
            #expect(throws: Refusal.outside) { try mac.starter().set(shown, on: false, pro: true) }
        }
        #expect(mac.agents.calls.isEmpty)
    }

    @Test func brokenAndUnusualFilesDoNoHarm() throws {
        try mac.file("Library/LaunchAgents/broken.plist")
        try mac.file("Library/LaunchAgents/readme.txt")
        try mac.launchAgent("com.apple.trick", program: "/bin/sh")
        try mac.write(mac.at("Library/LaunchAgents/slash.plist"), try PropertyListSerialization.data(
            fromPropertyList: ["Label": "../501/com.example.other", "Program": "sh"], format: .xml, options: 0), daysOld: 1)
        let labels = items().map(\.label)
        #expect(!labels.contains("broken") && labels.count == 4)
        for label in ["com.apple.trick", "../501/com.example.other"] {
            let odd = try item(label)
            #expect(!odd.canSwitch)
            #expect(throws: (any Error).self) { try mac.starter().set(odd, on: false, pro: true) }
        }
        #expect(mac.agents.calls.isEmpty)
    }

    // MARK: Switching

    @Test func switchingOffStopsItNowAndAtTheNextLogin() throws {
        try mac.starter().set(item("com.example.compass.helper"), on: false, pro: true)
        #expect(mac.agents.calls == ["disable com.example.compass.helper", "stop com.example.compass.helper"])
        #expect(try !item("com.example.compass.helper").isOn)

        try mac.starter().set(item("com.example.compass.helper"), on: true, pro: true)
        #expect(mac.agents.calls.suffix(2) == ["enable com.example.compass.helper", "start com.example.compass.helper.plist"])
        #expect(try item("com.example.compass.helper").isOn)
    }

    @Test func switchingNeedsPro() throws {
        #expect(throws: ProRequired.self) { try mac.starter().set(item("com.example.compass.helper"), on: false, pro: false) }
        #expect(mac.agents.calls.isEmpty)
    }

    @Test func aKeptAppKeepsItsStartupItem() throws {
        var choices = Choices()
        choices.keep.apps = [.compass]
        let kept = try item("com.example.compass.helper", choices)
        #expect(!kept.canSwitch && kept.finding == nil)
        #expect(throws: Refusal.kept("Compass")) { try mac.starter(choices).set(item("com.example.compass.helper"), on: false, pro: true) }
    }

    @Test func aFileThatChangedSinceTheScanIsLeftAlone() throws {
        let shown = try item("com.example.gone")
        try FileManager.default.removeItem(at: shown.url)
        try mac.launchAgent("com.example.other", program: "/bin/sh")
        try FileManager.default.moveItem(at: mac.at("Library/LaunchAgents/com.example.other.plist"), to: shown.url)
        #expect(throws: Refusal.replaced) { try mac.starter().set(shown, on: false, pro: true) }
        #expect(mac.agents.calls.isEmpty)
    }

    @Test func anItemCanBeRemovedWhileItsAppIsOpen() throws {
        let finding = try #require(try item("com.example.compass.helper").finding)
        #expect(try mac.remover(open: [.compass]).moveToTrash([finding], pro: true).done.count == 1)
    }
}

@Suite struct LaunchctlTests {
    @Test func readsBothWaysMacOSPrintsTheList() {
        let text = """
        disabled services = {
        \t\t"com.example.one" => disabled
        \t\t"com.example.two" => enabled
        \t\t"com.example.three" => true
        \t\t"com.example.four" => false
        \t}
        login item associations = {
        \t\t"com.example.five" => "something"
        \t}
        """
        #expect(Launchctl.overrides(in: text) == ["com.example.one": false, "com.example.two": true, "com.example.three": false, "com.example.four": true])
    }

    @Test func asksForThePersonsOwnSessionOnly() throws {
        let commands = RecordingCommands()
        let control = Launchctl(commands: commands)
        try control.setEnabled(false, label: "com.example.a")
        try control.stop(label: "com.example.a")
        try control.start(URL(fileURLWithPath: "/x/com.example.a.plist"))
        let session = "gui/\(getuid())"
        #expect(commands.calls == [
            "/bin/launchctl disable \(session)/com.example.a", "/bin/launchctl bootout \(session)/com.example.a",
            "/bin/launchctl bootstrap \(session) /x/com.example.a.plist",
        ])
    }

    @Test func stoppingSomethingThatDoesNotRunIsFine() throws {
        for status: Int32 in [3, 36, 113] { try Launchctl(commands: RecordingCommands(status: status)).stop(label: "com.example.a") }
        #expect(throws: (any Error).self) { try Launchctl(commands: RecordingCommands(status: 125)).stop(label: "com.example.a") }
        #expect(throws: (any Error).self) { try Launchctl(commands: RecordingCommands(status: 1)).setEnabled(true, label: "com.example.a") }
    }
}

extension MadeUpMac {
    func starter(_ choices: Choices = Choices()) -> StartupSwitch {
        StartupSwitch(rules: rules(choices), agents: agents)
    }
}

final class RecordingCommands: CommandRunner, @unchecked Sendable {
    private let lock = NSLock()
    private var log: [String] = []
    private let status: Int32

    init(status: Int32 = 0) { self.status = status }

    var calls: [String] { lock.withLock { log } }

    func run(_ tool: String, _ arguments: [String]) -> CommandResult {
        lock.withLock { log.append(([tool] + arguments).joined(separator: " ")) }
        return CommandResult(status: status, output: Data())
    }
}
