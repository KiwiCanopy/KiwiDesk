import Foundation
import Testing

@testable import KiwiDesk

/// Settings ▸ Bars & Pocket's cards (#3612, #4152 ▸ lane 6): their
/// order, Each bar and Pocket's Screen or area picker heading its bar
/// blocks, whose rows follow `BarsRowOrder.eachBar`, and the rows
/// after KiwiShelf's masters under one heading. Source scans, off the
/// main actor.
@Suite("Bars by bar wiring (#3612)")
struct BarsByBarWiringTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
    private static let bars = "Sources/KiwiDesk/Settings/Components/Bars/"

    private func squashed(_ file: String) throws -> String {
        let url = Self.root.appendingPathComponent(Self.bars + file)
        let text = try SourceScan.strippedSource(at: url)
            .split(whereSeparator: \.isWhitespace)
            .joined()
        #expect(!text.isEmpty)
        return text
    }

    /// The needle that draws `key`: a row, or the anchor a per-screen
    /// value lands its search on.
    private func needle(_ key: SettingKey) -> String {
        switch key {
        case .spaceBar(let k): "row(for:.spaceBar(.\(k)))"
        case .layoutAppBar(let k): "row(for:.layoutAppBar(.\(k)))"
        case .kiwishelf(.spaceBarScreenEdge): ".kiwishelfSpaceBarScreenEdges)"
        case .kiwishelf(.spaceBarScreenVisibility):
            ".kiwishelfSpaceBarScreenShows)"
        case .kiwishelf(.appBarScreenEdge): ".kiwishelfAppBarScreenEdges)"
        case .kiwishelf(.monocleAppBarScreenVisibility):
            ".kiwishelfMonocleScreenShows)"
        case .kiwishelf(.scrollingAppBarScreenVisibility):
            ".kiwishelfScrollingScreenShows)"
        case .kiwishelf(.pocketScreenEdge): ".kiwishelfPocketScreenEdges)"
        case .kiwishelf(let k): "row(for:.kiwishelf(.\(k)))"
        default: key.id
        }
    }

    @Test("the card draws its rows in the census order, by bar")
    func cardFollowsTheOrder() throws {
        // The picker's anchors, then the card's blocks, as drawn.
        let card = try squashed("EachBarCard.swift")
        let drawn = try squashed("EachBarCard+Scope.swift") + card
        #expect(card.contains("){scopeHeadblock(.spaceBar){"))
        var cursor = drawn.startIndex
        for key in BarsRowOrder.eachBar {
            let hit = try #require(
                drawn.range(of: needle(key), range: cursor..<drawn.endIndex),
                "\(key.id) out of order or missing"
            )
            cursor = hit.upperBound
        }
        for bar in ["spaceBar", "appBar", "pocket"] {
            #expect(card.contains("block(.\(bar)){"))
        }
    }

    @Test("the page draws its cards in the ruled order")
    func cardsInOrder() throws {
        let section = try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(
                "Sources/KiwiDesk/Settings/Sections/BarsSection.swift"
            )
        ).filter { !$0.isWhitespace }
        #expect(
            section.contains(
                "KiwiShelfCard(model:model)PocketCard(model:model)"
                    + "EachBarCard(model:model)SpaceBarCard(model:model)"
                    + "AppBarCard(model:model)"
            )
        )
    }

    @Test("the picker greys on one screen and anchors every hit")
    func pickerIsWired() throws {
        let head = try squashed("EachBarCard+Scope.swift")
        #expect(
            head.contains("help:offered?Self.scopeHelp:Self.oneScreenHelp")
        )
        #expect(head.contains("}.modifier(GreyOut(active:!offered))}"))
        #expect(head.contains("letoffered=model.offersScreenScopes"))
        #expect(
            head.contains(".searchAnchored(SettingsCatalog.bars.screenOrArea)")
        )
        // The caption under All screens.
        #expect(head.contains("ifscope==nil,!own.isEmpty{BarNote("))
        #expect(head.contains("Picker(label,selection:scopeBinding)"))
        #expect(head.contains("get:{scope}"))
        #expect(head.contains("picked:scope,"))
    }

    @Test("the rows after the container sit under one heading")
    func outOfViewHeading() throws {
        let card = try squashed("KiwiShelfCard.swift")
        #expect(card.contains("showGroupDivider()outOfViewGroupDivider()"))
        #expect(
            card.contains(
                "SettingsGroupHeading(title:SettingsCatalog.bars"
                    + ".kiwishelfOutOfView.text)"
                    + ".searchAnchored(SettingsCatalog.bars"
                    + ".kiwishelfOutOfView)"
                    + "ForEach(BarsRowOrder.kiwishelfOutOfView,"
            )
        )
        #expect(
            BarsRowOrder.kiwishelfOutOfView == [
                .kiwishelf(.menuBarIcon), .kiwishelf(.handleThickness),
                .kiwishelf(.revealStyle),
            ]
        )
    }

    /// The pick is navigation state (#3612): a Bars landing and
    /// leaving Bars clear it, so a bar-level row a hit names is
    /// drawn and Bars reopens on All screens, and the pop-up reads
    /// what the blocks edit.
    @Test("a landing and a reset clear the picked area")
    func landingClearsThePick() throws {
        let root = Self.root.appendingPathComponent(
            "Sources/KiwiDesk/Settings/"
        )
        func flat(_ file: String) throws -> String {
            try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let reveal = try flat("SettingsView+Reveal.swift")
        #expect(
            reveal.contains(
                "ifresolved.destination==.bars{model.nav.barsScope=nil}"
            )
        )
        // `SettingsNavigationResetTests` holds the reset's clear.
        let shell = try flat("SettingsView.swift")
        #expect(
            shell.contains(
                ".onChange(of:model.destination){old,_in"
                    + "ifold==.bars{model.nav.barsScope=nil}}"
            )
        )
    }
}
