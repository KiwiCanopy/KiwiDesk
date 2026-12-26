import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The lens page's wiring (#2103 PR 7, rulings 29, 41, 46): the
/// sites a unit test of the decision cannot see. Source scans over
/// whitespace-squashed, comment-blanked source.
@Suite("KiwiVision lens page wiring")
struct KiwiVisionLensWiringTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let dir =
        "Sources/KiwiDesk/Settings/Components/KiwiVision/"

    private static func squashed(_ path: String) throws -> String {
        let source = try SourceScan.blankedSource(
            at: root.appendingPathComponent(path)
        )
        return source.split(whereSeparator: \.isWhitespace).joined()
    }

    /// The lens container draws a page per live lens rather than
    /// walking its list, as Profiles' containers do: the section
    /// mounts the selected lens's page, the strip a chip per lens.
    @Test("the lens container is bespoke, a page per live lens")
    func lensContainerIsBespoke() throws {
        let section = try Self.squashed(
            "Sources/KiwiDesk/Settings/Sections/KiwiVisionSection.swift"
        )
        #expect(section.contains("KiwiVisionLensPage(model:model,lens:lens)"))
        #expect(!section.contains("KiwiVisionRowOrder.lenses"))
        let strip = try Self.squashed(Self.dir + "KiwiVisionLensStrip.swift")
        #expect(
            strip.contains(
                "[Self.defaultKey]+model.draftLenses.map(\\.name)"
            )
        )
        #expect(strip.contains("ForEach(names,id:\\.self)"))
    }

    /// The selection parks on `nav`, read through its one coalesced
    /// reading by the section, the strip and the picture (#1127).
    @Test("section, strip and picture read the one selection")
    func selectionIsCoalesced() throws {
        let read = "model.nav.kiwiVisionLensSelection(in:"
        let picture = try Self.squashed(
            Self.dir + "KiwiVisionPicture.swift"
        )
        #expect(
            picture.contains(
                "lens:model.nav.kiwiVisionLensSelection(in:model.draftLenses)"
            )
        )
        for file in [
            "Sources/KiwiDesk/Settings/Sections/KiwiVisionSection.swift",
            Self.dir + "KiwiVisionLensStrip.swift",
        ] {
            #expect(try Self.squashed(file).contains(read), "\(file)")
        }
    }

    /// A landing names no lens: every KiwiVision anchor but the
    /// strip's lives on the Focused window page.
    @Test("a reveal into KiwiVision lands on Focused window")
    func revealClearsTheLens() throws {
        let reveal = try Self.squashed(
            "Sources/KiwiDesk/Settings/SettingsView+Reveal.swift"
        )
        #expect(
            reveal.contains(
                "ifresolved.destination==.kiwiVision{"
                    + "model.nav.kiwiVisionLens=nil}"
            )
        )
    }

    /// The add chip greys under a Lua-owned setup through the
    /// census row's resolver; the chips stay live.
    @Test("the add chip asks the lenses row's gate")
    func addChipIsGated() throws {
        let strip = try Self.squashed(Self.dir + "KiwiVisionLensStrip.swift")
        #expect(strip.contains(".inertReason(for:.kiwiVision(.lenses))"))
        #expect(strip.contains(".disabled(addReason!=nil)"))
    }

    /// The header's recorder needs the coordinator Shortcuts holds
    /// for its own rows, and suspends the hotkeys while armed.
    @Test("the lens page provides a recorder coordinator")
    func pageProvidesTheCoordinator() throws {
        let page = try Self.squashed(Self.dir + "KiwiVisionLensPage.swift")
        // On the header alone: the page's cards are the column's own
        // children, and a modifier over them runs once per card.
        let header = try #require(
            page.range(of: "privatevarheader:someView{")
        )
        let body = page[..<header.lowerBound]
        for setup in [
            ".environmentObject(coordinator)",
            "coordinator.holdHotkeys(of:model)", ".onDisappear{",
        ] {
            #expect(page[header.upperBound...].contains(setup), "\(setup)")
            #expect(!body.contains(setup), "\(setup) runs per card")
        }
    }

    /// The page's cards and the overrides' are the page column's own
    /// children, one arrival step each (#4152): a stack around them
    /// is one step.
    @Test("no stack folds the lens page's cards into one step")
    func cardsAreTheColumnsOwn() throws {
        for (file, card, count) in [
            ("KiwiVisionLensPage.swift", "KiwiVisionLens", 3),
            ("KiwiVisionLensOverrides.swift", "SettingsSection(", 4),
        ] {
            let source = try Self.squashed(Self.dir + file)
            let body = try #require(
                SourceScan.declarationBody(
                    after: "varbody:someView",
                    in: source
                )
            )
            // Only `Group`, which adds no container, may hold a card.
            var holders: [Substring] = []
            var start = body.startIndex
            var cards = 0
            for index in body.indices {
                switch body[index] {
                case "{":
                    holders.append(body[start..<index])
                case "}":
                    _ = holders.popLast()
                default:
                    if body[index...].hasPrefix(card) {
                        cards += 1
                        #expect(
                            holders.allSatisfy {
                                $0.hasSuffix("Group")
                            },
                            "\(file): \(holders)"
                        )
                    }
                    continue
                }
                start = body.index(after: index)
            }
            #expect(cards == count, "\(file)")
        }
    }

    /// The picture heads the Dim and blur card, Default's and a
    /// lens's, at the height a card's head allows.
    @Test("the small picture heads both Dim and blur cards")
    @MainActor func pictureHeadsTheCard() throws {
        for (file, head) in [
            (
                "KiwiVisionLevelsCard.swift",
                "liveNote:LiveSettingNote.text){"
            ),
            (
                "KiwiVisionLensOverrides.swift",
                "SettingsSection(SettingsCatalog.kiwiVision.levelsCard"
                    + ".text){"
            ),
        ] {
            #expect(
                try Self.squashed(Self.dir + file)
                    .contains(head + "KiwiVisionPicture(model:model)"),
                "\(file)"
            )
        }
        #expect(KiwiVisionScene.drawn.height <= 96)
        #expect(KiwiVisionScene.drawn.height > 90)
        // The scale must not thin the ring below the other pictures'.
        let share = KiwiVisionScene.drawn.width / 348
        #expect(abs(KiwiVisionScene.ringBand.lowerBound * share - 1) < 0.01)
        #expect(abs(KiwiVisionScene.ringBand.upperBound * share - 4) < 0.01)
    }

    /// The fade waits for something to fade, and says for what.
    @Test("Fade curve names its two switches")
    @MainActor func fadeSaysWhatItNeeds() throws {
        LocalizationManager.shared.select("en")
        #expect(KiwiVisionLevelsCard.fadeNeeds == "Needs Dim or Blur")
        let card = try Self.squashed(Self.dir + "KiwiVisionLevelsCard.swift")
        #expect(
            card.contains(
                "elseifkey==.kiwiVision(.fadeCurve),nothingFades{"
                    + "NeedsCaption(text:Self.fadeNeeds)}"
            )
        )
    }

    /// New Lens… is offered where Settings can save a lens.
    @Test("KiwiHub offers New Lens… only to a GUI-managed setup")
    func newLensOfferIsWired() throws {
        let view = try Self.squashed(
            "Sources/KiwiDesk/Jump/JumpPanelController+View.swift"
        )
        #expect(view.contains("offersNewLens:core.isGuiManaged"))
    }

    /// The live blur and dark doors hand their `(for:)` twin the
    /// live look, so the plate and the Settings picture of the
    /// lens on read one door (borders-vision.md ▸ the blur door).
    @Test("the live doors hand the one door the live look")
    func liveDoorsDelegate() throws {
        let core = try Self.squashed(
            "Sources/KiwiDeskCore/App/KiwiCore+Vision.swift"
        )
        #expect(core.contains("kiwiVisionDrawsBlur(for:visionLook)"))
        #expect(core.contains("kiwiVisionShowsDark(for:visionLook)"))
    }

    /// Clear after and the Reminder grey through `GreyOut` (the well
    /// carries Clear after's), which
    /// dims the row: a bare `.disabled` leaves a field showing only
    /// its placeholder looking live.
    @Test("Other apps' gated rows dim, not only disable")
    func gatedRowsDim() throws {
        let card = try Self.squashed(
            Self.dir + "KiwiVisionLensOtherAppsCard.swift"
        )
        // Clear after greys with its well (`DependentWellWiringTests`).
        #expect(card.contains("DependentWell(greyed:!lens.keepFocus){"))
        #expect(
            card.contains(
                "reminderRow.modifier(GreyOut(active:!remindsAtAll))"
            )
        )
    }

    /// Every lens override has a row: a field added to
    /// `VisionLens.Overrides` resolves and saves, and without this
    /// would have no row on the page. The Lua-only ones
    /// (`VisionLens.luaOnlyOverrides`, #3246) have none; the scan
    /// reads the editor's one file.
    @Test("every lens override field has a row, save the fade's")
    func overridesHaveRows() throws {
        let fields = Mirror(reflecting: VisionLens.Overrides()).children
            .compactMap(\.label)
        #expect(!fields.isEmpty)
        // The fields the GUI's store strips, read off a lens with
        // every override set.
        var full = VisionLens(name: "All")
        full.overrides = VisionLens.Overrides(
            dim: 40,
            blur: true,
            appearance: .dark,
            fadeDuration: 500,
            fadeCurve: .linear,
            clearWallpaper: true,
            clearApp: true,
            maximize: .full
        )
        let luaOnly = Set(
            Mirror(reflecting: full.settingsDrawn.overrides).children
                .filter { "\($0.value)" == "nil" }
                .compactMap(\.label)
        )
        #expect(luaOnly == ["fadeDuration", "fadeCurve"])
        #expect(luaOnly.count == VisionLens.luaOnlyOverrides.count)
        // The crossing clears exactly the register's wire keys.
        #expect(
            Set(VisionLens.luaOnlyOverrides.map(\.rawValue))
                == Set(ConfigMigration.retiredLensFadeKeys)
        )
        let page = try Self.squashed(
            Self.dir + "KiwiVisionLensOverrides.swift"
        )
        for field in fields {
            let drawn = page.contains("\\.\(field)")
            if luaOnly.contains(field) {
                #expect(!drawn, "\(field) has a row")
            } else {
                #expect(drawn, "\(field) has no row")
            }
        }
        #expect(!page.contains("fadeCurve"))
        #expect(!page.contains("fadeDuration"))
    }
}
