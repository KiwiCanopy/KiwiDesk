import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which saved looks are a shipped look plus its own drawing (#3977):
/// the one finding the look picker's card and button and Settings' menu
/// share, read from saved values alone.
@Suite("Own wallpaper copies (#3977)")
@MainActor
struct OwnWallpaperCopyTests {
    typealias Fixture = LookDrawingFixture

    private static let file = String(repeating: "a", count: 64) + ".png"

    private func copies(
        _ saved: [ShelfLook],
        of desk: Fixture,
        worn: ShelfLook? = nil,
        has: Bool = true
    ) -> OwnWallpaperCopies {
        OwnWallpaperCopies(
            bundled: desk.core.bundledLooks,
            saved: saved.map(\.admitted),
            worn: worn,
            pictureIsOn: true,
            has: { _ in has }
        )
    }

    private func copy(
        _ look: ShelfLook,
        _ name: String,
        _ wallpaper: LookWallpaper?
    ) -> ShelfLook {
        var copy = look
        copy.name = name
        copy.wallpaper = wallpaper
        return copy
    }

    @Test("only an unchanged copy with the look's own drawing counts")
    func whatCounts() {
        let desk = Fixture(Fixture.wide)
        let glass = desk.glass
        let drawn = LookWallpaper.drawn(look: "Glass", [1: Self.file])
        var recoloured = copy(glass, "Glass 2", drawn)
        recoloured.colors["border.focused_color"] = "#123456"
        var restyled = copy(glass, "Glass 2", drawn)
        restyled.style["border.width"] = .number(9)
        for other in [
            recoloured, restyled, copy(glass, "Glass 2", nil),
            copy(glass, "Glass 2", .all(Self.file)),
            copy(glass, "Glass 2", .drawn(look: "Pill", [1: Self.file])),
        ] {
            let found = copies([other], of: desk)
            #expect(found[glass] == .saves(as: "Glass 3"))
            #expect(found.covered.isEmpty)
        }
        let own = copy(glass, "Glass 2", drawn)
        let found = copies([own], of: desk)
        #expect(found[glass] == .wears(own.admitted))
        #expect(found.covered == ["Glass 2": "Glass"])
        #expect(found[desk.bundled("Pill")] == .saves(as: "Pill 2"))
        #expect(found[own] == nil)
        // Its pictures are gone, so wearing it would set nothing.
        let empty = copies([own], of: desk, has: false)
        #expect(empty[glass] == .saves(as: "Glass 3"))
        #expect(empty.covered.isEmpty)
    }

    @Test("a renamed copy is worn again but keeps its own card")
    func renamedCopy() {
        let desk = Fixture(Fixture.wide)
        let drawn = LookWallpaper.drawn(look: "Glass", [1: Self.file])
        for name in ["Evening", "Glass 02", "Glass 1", "Glass 2 b"] {
            let own = copy(desk.glass, name, drawn)
            let found = copies([own], of: desk)
            #expect(found[desk.glass] == .wears(own.admitted), "\(name)")
            #expect(found.covered.isEmpty, "\(name)")
        }
        // The one without a card of its own comes first.
        let evening = copy(desk.glass, "Evening", drawn)
        let second = copy(desk.glass, "Glass 2", drawn)
        let both = copies([evening, second], of: desk)
        #expect(both[desk.glass] == .wears(second.admitted))
        let worn = copies([evening, second], of: desk, worn: evening.admitted)
        #expect(worn[desk.glass] == .wears(evening.admitted))
    }

    /// A shipped look's bar is thinner on a small main screen, so a copy
    /// saved at the laptop must still count at the desk.
    @Test("a copy saved on another screen still counts")
    func otherScreens() throws {
        let sizes = [
            CGSize(width: 1280, height: 800), CGSize(width: 1512, height: 982),
            CGSize(width: 1728, height: 1117),
            CGSize(width: 2560, height: 1440),
            CGSize(width: 3440, height: 1440),
            CGSize(width: 1440, height: 2560),
        ]
        var sets = sizes.map { [$0] }
        sets.append([sizes[1], sizes[3]])
        sets.append([sizes[3], sizes[1], sizes[5]])
        let all = sets.map { LookCatalog.bundled(sizes: $0) }
        var thick: Set<String> = []
        for mine in all {
            for theirs in all {
                for (a, b) in zip(mine, theirs) {
                    #expect(a.isPainted(as: b), "\(a.name)")
                    thick.insert("\(a.style["kiwishelf.thickness"]!)")
                }
            }
        }
        #expect(thick.count > 1)
        var other = all[0][0]
        other.style["kiwishelf.thickness"] = .number(51)
        #expect(!other.isPainted(as: all[0][0]))
    }

    /// Glass put on at the laptop's thickness matches only its copy once
    /// a large screen makes the bundled one thicker.
    @Test("a copy that matches by paint alone is not said to be on")
    func paintAloneIsNotOn() async throws {
        let desk = Fixture(Fixture.wide)
        let core = desk.core
        let glass = desk.glass
        var copy = try #require(
            try await core.lookWithOwnWallpaper(glass)?.look
        )
        let key = "kiwishelf.thickness"
        let other = try #require(
            StarterSetup.thicknesses.first { $0 != glass.style[key] }
        )
        copy.style[key] = other
        try core.lookLibrary.save(copy)
        copy.pick(into: &core.tiler.settings)
        func line() -> OwnWallpaperCopy? {
            core.ownWallpaperCopies(
                among: core.userLooks,
                worn: core.wornLibraryLook
            )[glass]
        }
        #expect(line() == .worn(copy))
        var plain = copy
        plain.wallpaper = nil
        plain.pick(into: &core.tiler.settings)
        #expect(core.wornLibraryLook?.name == copy.name)
        #expect(line() == .wears(copy))
    }

    @Test("a second press wears the first copy and draws nothing")
    func secondPress() async throws {
        let desk = Fixture(Fixture.wide)
        let pill = desk.bundled("Pill")
        let first = try #require(
            try await desk.core.lookWithOwnWallpaper(pill)
        )
        #expect(first.isNew && first.look.name == "Pill 2")
        #expect(desk.draws.count == 1)
        _ = try desk.core.renameLook(from: "Pill 2", to: "Evening")
        let second = try #require(
            try await desk.core.lookWithOwnWallpaper(pill)
        )
        #expect(!second.isNew && second.look.name == "Evening")
        #expect(desk.draws.count == 1)
        #expect(desk.core.userLooks.count == 1)
    }

    /// Settings and the picker, pressed while either still draws.
    @Test("two presses at once save one copy")
    func twoAtOnce() async throws {
        let desk = Fixture(Fixture.wide)
        let core = desk.core
        let glass = desk.glass
        let presses = (0..<2).map { _ in
            Task { try await core.lookWithOwnWallpaper(glass)?.isNew }
        }
        var new: [Bool?] = []
        for press in presses { new.append(try await press.value) }
        #expect(desk.draws.count == 2)
        #expect(new.filter { $0 == true }.count == 1)
        #expect(new.filter { $0 == false }.count == 1)
        #expect(core.userLooks.map(\.name) == ["Glass 2"])
        let kept = core.userLooks.first?.wallpaper
        #expect(
            kept.map { $0.names.allSatisfy(core.wallpaperLibrary.has) } == true
        )
    }

    @Test("a cancelled drawing saves no look and leaves no picture")
    func cancelledSavesNothing() async throws {
        let desk = Fixture(Fixture.wide, Fixture.tall)
        let glass = desk.glass
        var running: Task<Bool, any Error>?
        // Cancelled while the second screen's is drawn, the first kept.
        let seams = desk.core.lookWallpaperSeams
        let draw = seams.draw
        var draws = 0
        seams.draw = { look, settings, canvas in
            draws += 1
            let image = await draw(look, settings, canvas)
            if draws == 2 { running?.cancel() }
            return image
        }
        running = Task {
            try await desk.core.lookWithOwnWallpaper(glass) == nil
        }
        #expect(try await running?.value == true)
        #expect(draws == 2)
        #expect(desk.core.userLooks.isEmpty)
        #expect(desk.core.wallpaperLibrary.names().isEmpty)
    }
}
