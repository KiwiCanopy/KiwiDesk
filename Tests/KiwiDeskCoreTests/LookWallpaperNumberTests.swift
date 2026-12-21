import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which of a look's own pictures a monitor gets where the connected
/// screens are not as many as the pictures were stored for (#3954):
/// its own, by the number a saved setup of that size gave it.
@Suite("Look wallpaper screen number")
@MainActor
struct LookWallpaperNumberTests {
    /// A desk whose screens change, recording what each was set to.
    @MainActor
    private final class Desk {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3954-\(UUID().uuidString)")
        )
        private(set) var shown: [DisplayID: URL] = [:]
        private(set) var pictures: [String] = []

        init() throws {
            for side in 8...10 {
                pictures.append(
                    try core.wallpaperLibrary.add(
                        WallpaperLibraryTests.png(side)
                    )
                )
            }
            core.lookWallpaperSeams.desk = WallpaperDesk(
                current: { [unowned self] in shown[$0] },
                set: { [unowned self] url, display in
                    shown[display] = url
                    return true
                }
            )
            core.lookWallpaperSeams.armed = true
        }

        /// Three pictures, for Screens 1 to 3.
        var wallpaper: LookWallpaper {
            .perScreen([1: pictures[0], 2: pictures[1], 3: pictures[2]])
        }

        /// Connects exactly the named monitors, left to right.
        func connect(_ names: [String], firstID: DisplayID? = nil) {
            for display in core.state.workspaces.allDisplays {
                core.state.workspaces.removeDisplay(display.id)
            }
            shown = [:]
            for (index, name) in names.enumerated() {
                core.state.workspaces.upsertDisplay(
                    Display(
                        id: index == 0 && firstID != nil
                            ? firstID! : DisplayID(UInt32(index + 1)),
                        name: name,
                        frame: CGRect(
                            x: CGFloat(index) * 1440,
                            y: 0,
                            width: 1440,
                            height: 900
                        )
                    )
                )
            }
        }

        /// Saves a profile holding one setup, numbered as listed.
        func save(_ profile: String, _ names: String...) throws {
            var settings = TilingSettings()
            settings.lookWallpaper = wallpaper
            try core.profiles.write(
                Profile(
                    name: profile,
                    monitorSets: [
                        MonitorSet(monitors: names.map { "\($0):1440x900" })
                    ],
                    spaces: ["1"],
                    spaceModes: ["1": .bsp],
                    settings: settings
                )
            )
        }

        /// The numbers of the pictures the screens show, left to right.
        var worn: [Int?] {
            core.state.workspaces.allDisplays
                .sorted { $0.frame.minX < $1.frame.minX }
                .map { display in
                    shown[display.id]
                        .flatMap(core.wallpaperCopies.libraryName)
                        .flatMap(pictures.firstIndex)
                        .map { $0 + 1 }
                }
        }

        func wear(_ names: String...) -> [Int?] {
            connect(names)
            core.setWallpaper(wallpaper)
            return worn
        }
    }

    @Test("a monitor left alone keeps its own picture")
    func aloneKeepsItsOwn() throws {
        let desk = try Desk()
        try desk.save("Work", "A", "B", "C")
        #expect(desk.wear("A") == [1])
        #expect(desk.wear("B") == [2])
        #expect(desk.wear("C") == [3])
        #expect(desk.wear("C", "B") == [3, 2])
        #expect(desk.core.wallpaperShown(desk.core.asWorn(desk.wallpaper)))
    }

    @Test("a fourth screen gets the lowest picture, the others their own")
    func fourthScreen() throws {
        let desk = try Desk()
        try desk.save("Work", "A", "B", "C")
        #expect(desk.wear("D", "C", "B", "A") == [1, 3, 2, 1])
        #expect(desk.wear("C", "D") == [3, 1])
    }

    @Test("as many screens as pictures go by the live numbers")
    func sameCountIsLive() throws {
        let desk = try Desk()
        try desk.save("Work", "C", "B", "A")
        #expect(desk.wear("A", "B", "C") == [1, 2, 3])
    }

    @Test("a setup nobody saved leaves the live numbers")
    func unknownSetup() throws {
        let desk = try Desk()
        #expect(desk.wear("B", "C") == [1, 2])
        // One of another size, and one of other monitors.
        try desk.save("Two", "C", "B")
        try desk.save("Home", "X", "Y", "Z")
        #expect(desk.wear("B", "C") == [1, 2])
    }

    @Test("twins keep the picture of the number each takes")
    func twins() throws {
        let desk = try Desk()
        try desk.save("Work", "A", "T", "T")
        #expect(desk.wear("T", "T") == [2, 3])
        #expect(desk.wear("T") == [2])
    }

    @Test("the profile being loaded numbers the monitor, not another")
    func wornProfileFirst() throws {
        let desk = try Desk()
        try desk.save("Early", "B", "A", "C")
        try desk.save("Work", "A", "B", "C")
        #expect(desk.wear("B") == [1])
        desk.connect(["B"])
        desk.core.tiler.settings.lookWallpaper = nil
        try desk.core.loadProfile(named: "Work")
        #expect(desk.worn == [2])
    }

    @Test("the live profile's setup is asked first")
    func liveProfileFirst() throws {
        let desk = try Desk()
        try desk.save("Early", "B", "X", "Y")
        try desk.save("Work", "A", "B", "C")
        desk.connect(["A", "B", "C"])
        try desk.core.loadProfile(named: "Work")
        #expect(desk.wear("B") == [2])
    }

    @Test("the setup holding the most of the screens is asked first")
    func mostSharedFirst() throws {
        let desk = try Desk()
        try desk.save("Early", "B", "X", "Y")
        try desk.save("Work", "A", "B", "C")
        #expect(desk.wear("B", "C") == [2, 3])
    }

    @Test(
        "the look picker's preview shows what a wear sets",
        .enabled(if: NSScreen.main != nil)
    )
    func previewAgrees() throws {
        let screen = try #require(ScreenList.all.first)
        let id = try #require(screen.kiwiDisplayID)
        let desk = try Desk()
        try desk.save("Work", "A", "B", "C")
        desk.connect(["B"], firstID: id)
        #expect(
            desk.core.wallpaperName(desk.wallpaper, on: screen)
                == desk.pictures[1]
        )
    }

    @Test("a screen showing a full-screen app keeps its own picture")
    func fullScreenKeepsItsOwn() async throws {
        let desk = try Desk()
        try desk.save("Work", "A", "B", "C")
        desk.connect(["B"])
        // Per core: the process-wide override races (#4055).
        desk.core.desktopMemory.userSpaceVerdict = { _ in false }
        let read = await desk.core.readCurrentWallpaper(
            keeping: desk.wallpaper,
            for: "Dusk"
        )
        #expect(read.outcomes == [1: .fullScreenSpace])
        #expect(read.wallpaper == .all(desk.pictures[1]))
    }

    /// The verdict's own chain, no per-core answer pinned: the filed
    /// reading wins, and the live read answers where none was filed
    /// (#2937).
    @Test(
        "the filed verdict, else the live read, decides a full screen",
        arguments: [
            (["UUID-1": false], true, true),
            ([:], false, true),
            (["UUID-1": true], false, false),
        ]
    )
    func verdictChainDecides(
        filed: [String: Bool],
        live: Bool,
        fullScreen: Bool
    ) async throws {
        let desk = try Desk()
        try desk.save("Work", "A", "B", "C")
        desk.connect(["B"])
        desk.core.desktopMemory.readDisplayUUID = { _ in "UUID-1" }
        desk.core.desktopMemory.shownUserSpaces = filed
        desk.core.desktopMemory.liveSpaceIsUser = { _ in live }
        let read = await desk.core.readCurrentWallpaper(
            keeping: desk.wallpaper,
            for: "Dusk"
        )
        #expect((read.outcomes[1] == .fullScreenSpace) == fullScreen)
    }

    @Test("a dropped last picture keeps its number")
    func lastNumberIsKept() {
        #expect(
            LookWallpaper.filled([1: "a", 2: "b"], upTo: 3)
                == [1: "a", 2: "b", 3: "a"]
        )
        #expect(LookWallpaper.filled([2: "b"], upTo: 2) == [2: "b"])
        #expect(LookWallpaper.filled([:], upTo: 3).isEmpty)
    }
}
