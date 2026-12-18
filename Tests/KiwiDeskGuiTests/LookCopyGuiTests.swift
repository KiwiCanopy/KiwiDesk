import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A shipped look's wallpaper items (#3925): the menu and the drop
/// save a copy, its badge opens the same menu, and the app installs
/// the drawing. The views' halves are needled, as no test clicks a menu.
@Suite("Look copies in Settings (#3925)")
@MainActor
struct LookCopyGuiTests {
    private static func source(_ path: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/" + path)
        ).filter { !$0.isWhitespace }
    }

    private static let looks = "Settings/Components/Looks/"

    @Test("a shipped look offers no Remove, and its own drawing alone")
    func menuItems() {
        let shipped = ColorsRowOrder.bundledLooksContextMenu
        #expect(
            shipped == [
                .colours(.lookChooseWallpaper),
                .colours(.lookUseCurrentWallpaper),
                .colours(.lookUseOwnWallpaper),
            ]
        )
        #expect(
            !ColorsRowOrder.looksContextMenu
                .contains(.colours(.lookUseOwnWallpaper))
        )
    }

    @Test("the shipped group's menu and drop save a copy")
    func shippedTilesCopy() throws {
        let shelf = try Self.source(Self.looks + "LooksShelf.swift")
        let start = try #require(shelf.range(of: "varbundledGroup"))
        let end = try #require(
            shelf.range(
                of: "varuserGroup",
                range: start.upperBound..<shelf.endIndex
            )
        )
        let group = shelf[start.upperBound..<end.lowerBound]
        #expect(group.contains(".rowActions{bundledMenu(look)}"))
        #expect(group.contains("badge:AnyView(copyBadge(look)),"))
        #expect(group.contains("attachWallpaper(at:url,to:look,onCopy:true)"))
        #expect(
            shelf.contains("menuItem(key,look,divides:false,onCopy:true)")
        )
        #expect(shelf.contains("chooseWallpaper(for:look,onCopy:onCopy)"))
        #expect(
            shelf.contains("ifonCopy{copyWithCurrentWallpaper(look)}else{")
        )
        #expect(shelf.contains("{copyWithOwnWallpaper(look)}"))
    }

    /// The panel's picture and a dropped file reach Core's copy door,
    /// and a saved copy opens its rename.
    @Test("a chosen picture goes onto the copy, whose rename opens")
    func copyDoor() throws {
        let wallpaper = try Self.source(
            Self.looks + "LooksShelf+Wallpaper.swift"
        )
        #expect(
            wallpaper.contains("attachWallpaper(at:url,to:look,onCopy:onCopy)")
        )
        #expect(
            wallpaper.contains("attachWallpaper(data,to:look,onCopy:onCopy)")
        )
        #expect(
            wallpaper.contains(
                "ifonCopy{letcopy=trycore.copyLook(look,choosing:data)"
                    + "noteWallpaper(nil,on:look.name)"
                    + "showCopy(copy,of:look)}else{"
            )
        )
        let copy = try Self.source(Self.looks + "LooksShelf+Copy.swift")
        #expect(
            copy.contains(
                "ifcore.wears(look,in:model.config.settings)"
                    + "{model.applyLook(copy)}"
            )
        )
        #expect(
            copy.contains("copyRename=NameEditRequest(seed:copy.name,")
        )
        // The scroll comes first: an unbuilt tile opens no popover.
        let scroll = try #require(
            copy.range(of: "proxy.scrollTo(request.seed")
        )
        let open = try #require(copy.range(of: "renameRequest=request"))
        #expect(scroll.lowerBound < open.lowerBound)
        // A rename the user is typing in is never replaced.
        let free = try #require(
            copy.range(
                of: "guardrenameRequest==nil,saveRequest==nil,"
                    + "shareRequest==nilelse{copyRename=nil"
            )
        )
        #expect(free.lowerBound < scroll.lowerBound)
        #expect(copy.contains("WallpaperNotice(look:request.seed,text:$0)"))
        // A copy gone by now would leave a request nothing clears.
        let gone = try #require(
            copy.range(
                of: "guardmodel.userLooks.contains(where:"
                    + "{$0.name==request.seed})else{returncopyRename=nil}"
            )
        )
        #expect(gone.lowerBound < scroll.lowerBound)
        #expect(
            try Self.source(Self.looks + "LooksShelf.swift").contains(
                ".task(id:copyRename?.id){awaitopenCopyRename(proxy)}"
            )
        )
    }

    /// A copy shares its shipped look's paint, so both tiles would
    /// read applied: each surface asks Core among the library.
    @Test("the worn mark tells a copy from its shipped look")
    func wornMarkIsAmongTheLibrary() throws {
        #expect(
            try Self.source(Self.looks + "LookTile.swift").contains(
                "look.match(model.config.settings,among:"
                    + "model.core.bundledLooks+model.userLooks)"
            )
        )
        #expect(
            try Self.source(Self.looks + "SharedLookSection+Choice.swift")
                .contains("$0.match(draft,among:model.userLooks)==.applied")
        )
    }

    /// A 6K drawing takes seconds: its tile says so, and a second
    /// click would save a second copy, even from a page left and
    /// opened again, so the model holds it, not the view.
    @Test("a look's tile says its wallpaper is being drawn")
    func drawingIsShown() throws {
        let copy = try Self.source(Self.looks + "LooksShelf+Copy.swift")
        #expect(
            copy.contains(
                "guardmodel.lookCopies.drawing.insert(look.name)"
                    + ".insertedelse{return}Task{@MainActorin"
                    + "defer{model.lookCopies.drawing.remove(look.name)}"
            )
        )
        let shelf = try Self.source(Self.looks + "LooksShelf.swift")
        #expect(
            shelf.contains(
                "drawing:model.lookCopies.drawing.contains(look.name))"
            )
        )
        #expect(
            shelf.contains(
                "{copyWithOwnWallpaper(look)}"
                    + ".disabled(model.lookCopies.drawing"
                    + ".contains(look.name))"
            )
        )
        #expect(
            try Self.source(Self.looks + "LookTile.swift")
                .contains("ifdrawing{LookWallpaperDrawingCue()}")
        )
    }

    /// The hint teaches the drop with no saved look too.
    @Test("the drop hint asks only whether a picture is kept")
    func hintWithoutSavedLooks() throws {
        let badge = try Self.source(Self.looks + "LooksShelf+Badge.swift")
        #expect(
            badge.contains(
                "varwallpaperHint:someView{if!model.userLooks"
                    + ".contains(where:{$0.wallpaper!=nil}){"
            )
        )
    }

    /// A new copy had no picture a skipped screen could keep.
    @Test("a copy's full-screen line promises nothing kept")
    func fullScreenOnACopy() {
        LocalizationManager.shared.select("en")
        let outcomes: [Int: CurrentWallpaperOutcome] = [
            1: .stored, 2: .fullScreenSpace, 3: .notPictureFile,
        ]
        let copy = LooksShelf.narrate(outcomes, look: "Glass 2", onCopy: true)
        let saved = LooksShelf.narrate(outcomes, look: "Glass 2")
        #expect(saved?.contains("keeps what it had") == true)
        #expect(copy?.contains("keeps what it had") == false)
        #expect(copy?.contains("Screen 2") == true)
        #expect(copy?.contains("Screen 3") == true)
    }

    /// A note left on a shipped tile names that tile's item; one in
    /// a copy's rename names a saved look's.
    @Test("a skipped screen's note names its tile's item")
    func noteNamesTheTilesItem() throws {
        LocalizationManager.shared.select("en")
        let outcomes: [Int: CurrentWallpaperOutcome] = [1: .unreadable]
        let tile = LooksShelf.narrate(
            outcomes,
            look: "Glass",
            onCopy: true,
            onShippedTile: true
        )
        let rename = LooksShelf.narrate(
            outcomes,
            look: "Glass 2",
            onCopy: true
        )
        #expect(tile?.contains("Copy with Wallpaper…") == true)
        #expect(tile?.contains("Choose Wallpaper…") == false)
        #expect(rename?.contains("Choose Wallpaper…") == true)
        let copy = try Self.source(Self.looks + "LooksShelf+Copy.swift")
        #expect(copy.contains("onShippedTile:copy==nil"))
    }

    @Test("the app installs the drawing on the core")
    func drawingIsInstalled() throws {
        #expect(
            try Self.source("AppDelegate.swift").contains(
                "core.drawLookWallpaper=LookWallpaperDrawing.draw"
            )
        )
    }
}
