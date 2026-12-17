import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Looks shelf's wallpaper badge (#3478): visible at rest on a
/// saved tile and a shipped one (#3925), its glyph naming the state,
/// its items the row menu's own. Main actor: the statics it
/// reads live on views; its spend is a scan of three files and of
/// the look picker's folder.
@Suite("Look wallpaper badge")
@MainActor
struct LookWallpaperBadgeTests {
    static let a = String(repeating: "a", count: 64) + ".png"
    static let b = String(repeating: "b", count: 64) + ".png"

    @Test("the badge's items are the row menu's wallpaper items")
    func itemsAreTheRowMenus() {
        #expect(
            LooksShelf.wallpaperMenu == [
                .colours(.lookChooseWallpaper),
                .colours(.lookUseCurrentWallpaper),
                .colours(.lookRemoveWallpaper),
            ]
        )
    }

    @Test("the glyph's shape names none, one or a picture per screen")
    func glyphNamesTheState() {
        typealias Badge = LookWallpaperBadge<EmptyView>
        let symbols = [
            Badge.symbol(for: nil),
            Badge.symbol(for: .all(Self.a)),
            Badge.symbol(for: .perScreen([1: Self.a, 2: Self.b])),
        ]
        #expect(Set(symbols).count == 3)
        #expect(symbols[0] == "photo.badge.plus")
    }

    /// Each group mounts its own badge, and the tile draws it outside
    /// its button, whose label takes no clicks for a menu inside it.
    /// Simple's Look line and the look picker take none (#3925).
    @Test("both groups mount their badge, over the tile's button")
    func tilesMountIt() throws {
        let components = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/Components")
        let dir = components.appendingPathComponent("Looks")
        let shelf = try SourceScan.strippedSource(
            at: dir.appendingPathComponent("LooksShelf.swift")
        ).filter { !$0.isWhitespace }
        let shipped = try #require(shelf.range(of: "varbundledGroup"))
        let user = try #require(shelf.range(of: "varuserGroup"))
        let end = try #require(
            shelf.range(
                of: "privatefuncgroupHeader",
                range: user.upperBound..<shelf.endIndex
            )
        )
        // `card(` both groups call hands its badge on unchanged.
        for (badge, group) in [
            ("copyBadge(", shelf[shipped.upperBound..<user.lowerBound]),
            ("wallpaperBadge(", shelf[user.upperBound..<end.lowerBound]),
        ] {
            #expect(shelf.ranges(of: badge).count == 1, "\(badge)")
            #expect(group.contains("badge:AnyView(\(badge)look))"))
        }
        #expect(shelf.contains("badge:badge,"))
        let simple = try SourceScan.strippedSource(
            at: components.appendingPathComponent(
                "Simple/SimpleLookCard.swift"
            )
        )
        #expect(!simple.contains("adge"))
        let picker = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/LookPicker")
        let files = try FileManager.default
            .contentsOfDirectory(atPath: picker.path)
            .filter { $0.hasSuffix(".swift") }
        #expect(files.count > 5)
        for file in files {
            let source = try SourceScan.strippedSource(
                at: picker.appendingPathComponent(file)
            )
            #expect(!source.contains("WallpaperBadge"), "\(file)")
        }
        let tile = try SourceScan.strippedSource(
            at: dir.appendingPathComponent("LookTile.swift")
        ).filter { !$0.isWhitespace }
        let button = try #require(tile.range(of: "Button(action:apply)"))
        let overlay = try #require(
            tile.range(of: ".overlay(alignment:.topTrailing){letrisen")
        )
        let style = try #require(tile.range(of: ".buttonStyle(.plain)"))
        #expect(button.lowerBound < style.lowerBound)
        #expect(style.lowerBound < overlay.lowerBound)
        #expect(
            tile[overlay.upperBound...].hasPrefix(
                "=pointerOver&&isEnabled&&!appliedbadge?"
            )
        )
    }

    /// The drawing reads the state: the badge's glyph is its own
    /// wallpaper's, and its menu draws every item of the list.
    @Test("the badge draws its state and every item")
    func badgeDrawsItsState() throws {
        let dir = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Looks"
            )
        let view = try SourceScan.strippedSource(
            at: dir.appendingPathComponent("LookWallpaperBadge.swift")
        ).filter { !$0.isWhitespace }
        #expect(view.contains("Image(systemName:symbol)"))
        #expect(
            view.contains(
                "privatevarsymbol:String{Self.symbol(for:wallpaper)}"
            )
        )
        // A shipped tile's says what its items do: save a copy.
        #expect(
            view.contains("ifonCopy{returnL(\"looks.wallpaper.badge.copy\"")
        )
        let shelf = try SourceScan.strippedSource(
            at: dir.appendingPathComponent("LooksShelf+Badge.swift")
        ).filter { !$0.isWhitespace }
        #expect(
            shelf.contains(
                "ForEach(Self.wallpaperMenu,id:\\.id){keyin"
                    + "menuItem(key,look,divides:false)"
            )
        )
        #expect(
            shelf.contains(
                "LookWallpaperBadge(wallpaper:nil,onCopy:true){"
                    + "bundledMenu(look)}"
            )
        )
    }
}
