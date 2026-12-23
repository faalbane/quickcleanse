import Foundation
import Testing
@testable import QuickCleanse

@Suite struct MemoryTests {
    private let compass = OpenApp(ref: .compass, path: "/Applications/Compass.app")

    @Test func helpersAreAddedToTheirApp() throws {
        let easel = OpenApp(ref: AppRef(bundleID: "com.example.easel", name: "Easel"), path: "/Applications/Easel.app")
        let table = MemoryTable.rows(for: [easel, compass], from: [
            ProcessUsage(path: "/Applications/Compass.app/Contents/MacOS/Compass", bytes: 300),
            ProcessUsage(path: "/Applications/Compass.app/Contents/Frameworks/Compass Helper.app/Contents/MacOS/Compass Helper", bytes: 500),
            ProcessUsage(path: "/Applications/Easel.app/Contents/MacOS/Easel", bytes: 100),
            ProcessUsage(path: "/Applications/Easel.app.old/Contents/MacOS/Easel", bytes: 9_000),
            ProcessUsage(path: "/usr/libexec/something", bytes: 9_000),
        ])
        #expect(table.map(\.name) == ["Compass", "Easel"])
        #expect(table.map(\.bytes) == [800, 100])
        #expect(table.map(\.processes) == [2, 1])
    }

    @Test func anAppInsideAnotherIsPartOfIt() {
        let inner = OpenApp(ref: AppRef(bundleID: "com.example.compass.menu", name: "Compass Menu"), path: "/Applications/Compass.app/Contents/Library/Menu.app")
        let usage = [
            ProcessUsage(path: "/Applications/Compass.app/Contents/MacOS/Compass", bytes: 300),
            ProcessUsage(path: "/Applications/Compass.app/Contents/Library/Menu.app/Contents/MacOS/Menu", bytes: 50),
        ]
        #expect(MemoryTable.rows(for: [inner, compass], from: usage).map(\.bytes) == [350])
        #expect(MemoryTable.rows(for: [inner], from: usage).map(\.name) == ["Compass Menu"])
    }

    @Test func webPagesAreARowOfTheirOwnWithoutAQuitButton() {
        let web = "/System/Library/Frameworks/WebKit.framework/Versions/A/XPCServices/com.apple.WebKit.WebContent.xpc/Contents/MacOS/com.apple.WebKit.WebContent"
        let table = MemoryTable.rows(for: [compass], from: [ProcessUsage(path: web, bytes: 700), ProcessUsage(path: web, bytes: 200)])
        #expect(table.map(\.bytes) == [900] && table.first?.processes == 2 && table.first?.app == nil)
    }

    @Test func anAppMacOSGivesNoNumberForIsLeftOut() {
        #expect(MemoryTable.rows(for: [compass], from: []).isEmpty)
    }

    @Test func usedMemoryIsWhatActivityMonitorShows() {
        // App memory (without what can be purged), wired and compressed.
        #expect(MemoryUse.used(internalPages: 600, purgeable: 50, wired: 200, compressed: 100, pageSize: 16_384) == 850 * 16_384)
        #expect(MemoryUse.used(internalPages: 10, purgeable: 50, wired: 0, compressed: 0, pageSize: 16_384) == 0)
    }

    @Test func pressureComesFromMacOS() {
        #expect(MemoryUse.Pressure(level: 1) == .normal && MemoryUse.Pressure(level: 2) == .high && MemoryUse.Pressure(level: 4) == .critical)
        #expect(MemoryUse.Pressure(level: 0) == .normal)
    }
}
