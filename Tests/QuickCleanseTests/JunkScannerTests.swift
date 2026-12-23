import Foundation
import Testing
@testable import QuickCleanse

@Suite struct JunkScannerTests {
    let mac: MadeUpMac

    init() throws { mac = try MadeUpMac() }

    private func scan(_ choices: Choices = Choices(), open: [AppRef] = [], now: Date = Date()) -> [Finding] {
        found { JunkScanner(places: mac.places, rules: mac.rules(choices, open: open), now: now).scan($0) }
    }

    @Test func namesACacheAfterItsApp() throws {
        try mac.app("Compass", id: "com.example.compass")
        try mac.file("Library/Caches/com.example.compass/data", bytes: 2_000_000)
        try mac.file("Library/Caches/com.example.compass.updates/data", bytes: 2_000_000)
        try mac.file("Library/Caches/com.example.gone/data", bytes: 2_000_000)
        let caches = scan()
        #expect(caches.map(\.name) == ["Compass", "Compass (updates)", "com.example.gone"])
        #expect(caches.allSatisfy { $0.category == .cache && $0.isTicked && $0.bytes >= 2_000_000 })
    }

    @Test func theCacheOfAnOpenAppIsListedButNotTicked() throws {
        try mac.file("Library/Caches/com.example.compass/data", bytes: 2_000_000)
        let cache = try #require(scan(open: [.compass]).first)
        #expect(cache.name == "Compass" && !cache.isTicked && cache.isInUse && cache.why.contains("Compass is open"))
    }

    @Test func aCacheUsedInTheLastDayIsNotTicked() throws {
        try mac.file("Library/Caches/com.example.compass/old", bytes: 2_000_000)
        try mac.file("Library/Caches/com.example.compass/deep/down/new", daysOld: 0.5)
        #expect(scan().map(\.isTicked) == [false])
    }

    @Test func aCacheNobodyIsKnownToOwnIsNotTicked() throws {
        try mac.file("Library/Caches/browsers-for-tests/data", bytes: 2_000_000)
        #expect(scan().map(\.isTicked) == [false])
    }

    @Test func aFolderNamedAfterACompanyIsNotTicked() throws {
        try mac.app("Northlight", id: "com.lumen.browser")
        try mac.file("Library/Caches/Lumen/Browser/data", bytes: 2_000_000)
        try mac.file("Library/Logs/Lumen/browser.log", bytes: 2_000_000)
        let found = scan()
        #expect(found.map(\.name) == ["Lumen", "Lumen"])
        #expect(found.allSatisfy { !$0.isTicked && $0.why.contains("company") })
    }

    /// Nothing makes these again, so only the folders beside them may go.
    @Test func localHistoryAndEnvironmentsAreNeverOffered() throws {
        try mac.app("Quill", id: "com.example.quill")
        let precious = try [
            "JetBrains/IntelliJIdea2025.3/LocalHistory/changes", "Google/AndroidStudio2025.2/localhistory/changes", "pypoetry/virtualenvs/shop/lib", "com.example.quill/a/b/LocalHistory/x",
        ].map { try mac.file("Library/Caches/\($0)", bytes: 2_000_000) }
        for path in ["JetBrains/IntelliJIdea2025.3/index/x", "JetBrains/Toolbox/x", "Google/Earth/x", "pypoetry/artifacts/x", "com.example.quill/a/b/c/x", "com.example.quill/d/x"] {
            try mac.file("Library/Caches/\(path)", bytes: 2_000_000)
        }
        let found = scan()
        #expect(found.map(\.name) == ["Quill/a/b/c", "Quill/d", "Google/Earth", "JetBrains/IntelliJIdea2025.3/index", "JetBrains/Toolbox", "pypoetry/artifacts"])
        #expect(try mac.remover().moveToTrash(found, pro: false).skipped.isEmpty)
        #expect(precious.allSatisfy(mac.exists))
    }

    @Test func leavesOutWhatIsNotItsBusiness() throws {
        for name in ["com.apple.Safari", "CloudKit", "Homebrew", "org.swift.swiftpm", "pip", ".hidden"] {
            try mac.file("Library/Caches/\(name)/data", bytes: 2_000_000)
        }
        try mac.file("Library/Caches/com.example.tiny/data", bytes: 5_000)
        try mac.link("Library/Caches/com.example.linked", to: mac.file("Documents/big/data", bytes: 2_000_000).deletingLastPathComponent())
        try mac.file("Library/Caches/com.example.kept/data", bytes: 2_000_000)
        var choices = Choices()
        choices.keep.apps = [AppRef(bundleID: "com.example.kept", name: "Kept")]
        #expect(scan(choices).isEmpty)
    }

    @Test func onlyOldCrashReportsCount() throws {
        try mac.file("Library/Logs/DiagnosticReports/Compass-2026-01-02-030405.ips", daysOld: 8)
        try mac.file("Library/Logs/DiagnosticReports/Retired/My-App_2025-01-02-030405_Mac.crash", daysOld: 300)
        try mac.file("Library/Logs/DiagnosticReports/Compass-2026-01-08-030405.ips", daysOld: 6)
        try mac.file("Library/Logs/DiagnosticReports/notes.txt", daysOld: 300)
        let reports = scan()
        #expect(reports.map(\.name) == ["Compass", "My-App"])
        #expect(reports.allSatisfy { $0.category == .crashReport && $0.isTicked })
    }

    @Test func logsAreFoundWithoutTheCrashReports() throws {
        try mac.app("Compass", id: "com.example.compass")
        try mac.file("Library/Logs/Compass/today.log", bytes: 3_000_000)
        try mac.file("Library/Logs/DiagnosticReports/Compass-2026-01-08-030405.ips", bytes: 3_000_000, daysOld: 1)
        #expect(scan().map(\.category) == [.log])
        #expect(scan().map(\.name) == ["Compass"])
    }

    @Test func oldInstallersAreListedButNeverTicked() throws {
        try mac.file("Downloads/Compass 4.dmg", daysOld: 100)
        try mac.file("Downloads/Easel.pkg", daysOld: 100)
        try mac.file("Downloads/taxes.pdf", daysOld: 100)
        // Downloaded now, although the server dated it long ago.
        #expect(scan().isEmpty)
        let installers = scan(now: Date(timeIntervalSinceNow: 31 * 86_400))
        #expect(installers.map(\.name) == ["Compass 4.dmg", "Easel.pkg"])
        #expect(installers.allSatisfy { $0.category == .installer && !$0.isTicked })
    }

    @Test func aHardLinkedFileCountsOnce() throws {
        let first = try mac.file("Library/Caches/com.example.one/data", bytes: 4_000_000)
        try mac.folder("Library/Caches/com.example.two")
        try FileManager.default.linkItem(at: first, to: mac.at("Library/Caches/com.example.two/data"))
        try FileManager.default.linkItem(at: first, to: mac.at("Library/Caches/com.example.one/again"))
        let bytes = scan().map(\.bytes)
        #expect(bytes.count == 1 && bytes[0] < 5_000_000)
    }

    @Test func aFolderMacOSWillNotOpenIsReported() throws {
        try #require(getuid() != 0)
        let downloads = try mac.folder("Downloads")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: downloads.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: downloads.path) }
        var closed: [ClosedFolder] = []
        JunkScanner(places: mac.places, rules: mac.rules(), now: Date()).scan { if case .closed(let folder) = $0 { closed.append(folder) } }
        #expect(closed.map(\.url) == [downloads] && closed.map(\.page) == [.filesAndFolders])
    }

    @Test func stopsWhenCancelled() async throws {
        try mac.file("Library/Caches/com.example.compass/data", bytes: 2_000_000)
        let scanner = JunkScanner(places: mac.places, rules: mac.rules(), now: Date())
        let findings = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return found { scanner.scan($0) }
        }.value
        #expect(findings.isEmpty)
    }
}

/// The findings a scan reports, without its progress.
func found(_ scan: ((ScanEvent) -> Void) -> Void) -> [Finding] {
    var findings: [Finding] = []
    scan { if case .found(let finding) = $0 { findings.append(finding) } }
    return findings
}
