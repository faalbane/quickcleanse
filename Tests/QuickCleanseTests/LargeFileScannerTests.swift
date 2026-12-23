import Foundation
import Testing
@testable import QuickCleanse

@Suite struct LargeFileScannerTests {
    let mac: MadeUpMac

    init() throws { mac = try MadeUpMac() }

    private func scan(_ folders: [URL], lastOpened: @escaping @Sendable (URL) -> Date? = { _ in nil }) -> [Finding] {
        found { LargeFileScanner(rules: mac.rules(Choices(largeFileFolders: folders)), minimum: 1_000_000, lastOpened: lastOpened).scan($0) }
    }

    @Test func findsFilesOfTheMinimumSizeAndTicksNone() throws {
        try mac.file("Movies/film.mov", bytes: 2_000_000)
        try mac.file("Movies/holiday/clip.mov", bytes: 1_100_000)
        try mac.file("Movies/small.mov", bytes: 500_000)
        let opened = Date(timeIntervalSince1970: 1_700_000_000)
        let files = scan([mac.at("Movies")]) { $0.lastPathComponent == "film.mov" ? opened : nil }
        #expect(Set(files.map(\.name)) == ["film.mov", "clip.mov"])
        #expect(files.allSatisfy { !$0.isTicked && $0.category == .largeFile })
        #expect(files.first { $0.name == "film.mov" }?.lastUsed == opened)
        #expect(files.first { $0.name == "clip.mov" }?.lastUsed == nil)
    }

    @Test func theThresholdIsAHundredMegabytes() {
        #expect(LargeFileScanner.defaultMinimum == 100_000_000)
    }

    @Test func staysOutOfLibraryHiddenFoldersAndLibrariesOfMedia() throws {
        for path in [
            "Library/Messages/chat.db", ".config/model.bin", "Code/.git/objects/pack/p.pack", "Pictures/Photos Library.photoslibrary/originals/1.heic",
            ".Trash/old.mov", "Videos/film.mov",
        ] { try mac.file(path, bytes: 2_000_000) }
        #expect(scan([mac.home]).map(\.name) == ["film.mov"])
    }

    @Test func aPackageIsOneItem() throws {
        try mac.file("Movies/Holiday.fcpbundle/media/1.mov", bytes: 700_000)
        try mac.file("Movies/Holiday.fcpbundle/media/2.mov", bytes: 700_000)
        let files = scan([mac.at("Movies")])
        #expect(files.map(\.name) == ["Holiday.fcpbundle"])
        #expect((files.first?.bytes ?? 0) >= 1_400_000)
    }

    @Test func doesNotFollowLinksOrCountAFileTwice() throws {
        let film = try mac.file("Elsewhere/film.mov", bytes: 2_000_000)
        try mac.link("Movies/link", to: film.deletingLastPathComponent())
        try mac.link("Movies/film link.mov", to: film)
        #expect(scan([mac.at("Movies")]).isEmpty)
        // A folder inside another chosen folder is not looked through twice.
        try mac.file("Movies/inside/clip.mov", bytes: 2_000_000)
        #expect(scan([mac.at("Movies"), mac.at("Movies/inside")]).map(\.name) == ["clip.mov"])
    }

    @Test func saysWhatRemovingAFileFromACloudFolderDoes() throws {
        try mac.file("Library/CloudStorage/Example/film.mov", bytes: 2_000_000)
        try mac.file("Movies/clip.mov", bytes: 2_000_000)
        let files = scan([mac.at("Library/CloudStorage/Example"), mac.at("Movies")])
        #expect(files.map(\.name) == ["film.mov", "clip.mov"])
        #expect(files.map(\.why.isEmpty) == [false, true])
    }

    @Test func aFolderOfAnotherPersonIsPassedOverInSilence() throws {
        try mac.file("Movies/clip.mov", bytes: 2_000_000)
        let theirs = try mac.folder("Movies/theirs")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: theirs.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: theirs.path) }
        var closed = 0, files = 0
        LargeFileScanner(rules: mac.rules(Choices(largeFileFolders: [mac.at("Movies")])), minimum: 1_000_000, lastOpened: { _ in nil }).scan {
            if case .closed = $0 { closed += 1 }
            if case .found = $0 { files += 1 }
        }
        #expect(closed == 0 && files == 1)
    }

    @Test func aFolderThatIsNotThereIsReported() {
        var missing: [URL] = []
        LargeFileScanner(rules: mac.rules(Choices(largeFileFolders: [mac.at("Gone")])), lastOpened: { _ in nil }).scan { if case .missing(let url) = $0 { missing.append(url) } }
        #expect(missing.map(\.path) == [mac.at("Gone").path])
    }
}

@Suite struct ChosenFolderTests {
    let mac: MadeUpMac

    init() throws { mac = try MadeUpMac() }

    @Test func largeFilesMayComeFromHomeAndOtherDisks() throws {
        for url in [mac.home, try mac.folder("Movies"), try mac.folder("Documents/old"), mac.places.volumes.appendingPathComponent("Media"), try mac.folder("Library/CloudStorage/Example")] {
            #expect(ChosenFolder.problem(with: url, for: .largeFile, in: mac.places) == nil, "refused \(url.path)")
        }
        for url in [mac.places.library, mac.at("Library/Caches"), mac.places.applications[0], URL(fileURLWithPath: "/"), URL(fileURLWithPath: "/System"), mac.places.volumes] {
            #expect(ChosenFolder.problem(with: url, for: .largeFile, in: mac.places) != nil, "allowed \(url.path)")
        }
    }

    @Test func projectsHaveToBeInHomeAndOutsideDocuments() throws {
        for url in [mac.home, try mac.folder("Code")] {
            #expect(ChosenFolder.problem(with: url, for: .nodeModules, in: mac.places) == nil)
        }
        for url in [try mac.folder("Documents"), try mac.folder("Documents/code"), try mac.folder("Desktop"), mac.places.library, mac.places.volumes.appendingPathComponent("Work")] {
            #expect(ChosenFolder.problem(with: url, for: .nodeModules, in: mac.places) != nil, "allowed \(url.path)")
        }
    }
}
