import Foundation
import Testing
@testable import QuickCleanse

/// A disk can hold any number. None of them may end a scan with a crash.
@Suite struct OddDiskTests {
    let mac: MadeUpMac

    init() throws { mac = try MadeUpMac() }

    /// Files copied from Windows can carry this date.
    private func setBirthTo1601(_ url: URL) throws {
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: -11_644_473_600)], ofItemAtPath: url.path)
        var status = stat()
        #expect(lstat(url.path, &status) == 0 && status.st_birthtimespec.tv_sec < -9_000_000_000)
    }

    @Test func aDateOf1601DoesNotEndTheScan() throws {
        let cache = try mac.file("Library/Caches/com.example.compass/data", bytes: 2_000_000).deletingLastPathComponent()
        let film = try mac.file("Movies/film.mov", bytes: 2_000_000), app = try mac.app("Compass", id: "com.example.compass")
        for item in [cache, film, app] { try setBirthTo1601(item) }
        let rules = mac.rules(Choices(largeFileFolders: [mac.at("Movies")]))
        let found = found { JunkScanner(places: mac.places, rules: rules, now: Date()).scan($0) }
            + found { LargeFileScanner(rules: rules, minimum: 1_000_000, lastOpened: { _ in nil }).scan($0) }
        #expect(found.map(\.name) == ["Compass", "film.mov"])
        var apps = 0
        AppScanner(places: mac.places, rules: rules, lastOpened: { _ in nil }).scan { _ in apps += 1 }
        #expect(apps == 1)
        let outcome = try mac.remover(Choices(largeFileFolders: [mac.at("Movies")])).moveToTrash(found, pro: true)
        #expect(outcome.done.count == 2 && mac.remover().putBack(outcome.done).done.count == 2)
    }

    @Test func impossibleSizesAndDatesAreCutOff() {
        var status = stat()
        for (blocks, bytes) in [(blkcnt_t.max, stat.mostBytes), (-1, 0), (8, 4_096)] {
            status.st_blocks = blocks
            #expect(status.bytesOnDisk == bytes)
        }
        #expect(timespec(tv_sec: .max, tv_nsec: 0).date == .distantFuture && timespec(tv_sec: .min, tv_nsec: 0).date == .distantPast)
        #expect(!Wording.ago(timespec(tv_sec: .min, tv_nsec: 0).date).isEmpty)
    }
}
