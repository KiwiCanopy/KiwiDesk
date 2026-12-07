import Foundation
import Testing

/// The New Screen Setup picture's temporary seed (#3802): each card
/// draws the seed Core names for it, as a chip with no pull-down,
/// and the caption saying how to replace it shows only where the
/// chips move.
@Suite("New Screen Setup seed chip wiring (#3802)")
struct NewScreenSetupSeedWiringTests {
    private static let root = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk/NewScreenSetup")

    private func flat(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: Self.root.appendingPathComponent(file)
        )
        .split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("a card draws its screen's seed with the seed chip")
    func cardDrawsTheSeed() throws {
        let picture = try flat("NewScreenSetupPicture.swift")
        #expect(
            picture.occurrences(
                of: "ifletseed=screen.seed{"
                    + "NewScreenSetupSeedChip(model:model,space:seed)"
            ) == 1
        )
    }

    @Test("the seed chip has no pull-down to move it")
    func seedChipDoesNotMove() throws {
        let chips = try flat("NewScreenSetupSpaceChip.swift")
        let start = try #require(
            chips.range(of: "structNewScreenSetupSeedChip:View{")
        )
        let rest = chips[start.upperBound...]
        let end =
            rest.range(of: "extensionView{")?.lowerBound
            ?? rest.endIndex
        let body = String(rest[..<end])
        #expect(body.contains("chipPlate()"))
        #expect(body.contains("NewScreenSetupWords.seedHelp("))
        #expect(!body.contains("Menu{"))
        #expect(!body.contains("model.move("))
        #expect(!body.contains("menuTriggerHover"))
    }

    @Test("the replace caption shows only where the chips move")
    func captionOnlyWhereChipsMove() throws {
        let picture = try flat("NewScreenSetupPicture.swift")
        #expect(
            picture.occurrences(
                of: "ifmodel.movesSpaces,"
                    + "screens.contains(where:{$0.seed!=nil}),"
                    + "letname=model.picked{"
                    + "caption(NewScreenSetupWords.temporaryCaption(name))"
            ) == 1
        )
    }
}
