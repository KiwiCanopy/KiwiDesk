import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A lens's app rows: name and controls on one line where the card
/// holds the widest of each, else the controls under every name
/// (#4152 ▸ lane 8c).
///
/// Main-actor spend: two hosted control rows per catalog.
@Suite("Lens app rows fit (#4152)")
@MainActor
struct LensAppRowFitTests {
    private typealias Fixture = DrawnPagesFixture

    @Test("the widest row decides for the card")
    func oneDecision() {
        let fit = LensAppRowFit(name: 100)
        let need =
            LensAppRowFit.nameInset + 100 + 200 + 20 + 3 * LensAppRowFit.gap
        #expect(!fit.stacks(in: need, controls: 200, trash: 20))
        #expect(fit.stacks(in: need - 1, controls: 200, trash: 20))
        #expect(!fit.stacks(in: nil, controls: 200, trash: 20))
        #expect(!fit.stacks(in: 10, controls: nil, trash: 20))
        #expect(!fit.stacks(in: 10, controls: 200, trash: nil))
        let long = "A rather long application name"
        #expect(
            LensAppRowFit(names: ["Mail", long, "Music"])
                == LensAppRowFit(names: [long])
        )
    }

    /// The counted name is the drawn one, so one line never cuts it.
    @Test("the counted name covers the drawn label")
    func countedNameCoversTheLabel() {
        for app in ["com.apple.TextEdit", "com.apple.ScriptEditor2"] {
            let name = KeybindingCatalog.displayName(forBundleID: app)
            let drawn = PageFit.natural(AppPickerRowLabel(key: app))
            let counted =
                LensAppRowFit.nameInset + LensAppRowFit(names: [name]).name
            #expect(drawn > LensAppRowFit.nameInset + 10)
            #expect(drawn <= counted + 0.5, "\(name): \(drawn), \(counted)")
        }
    }

    @Test("the controls fit under the name in every catalog")
    func controlsFitBelow() throws {
        defer { LocalizationManager.shared.select("en") }
        let model = Fixture.model()
        let lens = try #require(
            model.draftLenses.first { $0.name == Fixture.lens }
        )
        let card = KiwiVisionLensAppsCard(model: model, lens: lens)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            for titled in [false, true] {
                let width = PageFit.natural(
                    card.controls("com.apple.TextEdit", titled: titled)
                )
                #expect(width > 100, "\(code) measured nothing")
                #expect(
                    LensAppRowFit.nameInset + width <= PageFit.interior,
                    "\(code): \(width) in \(PageFit.interior)"
                )
            }
        }
    }

    /// The card reads the one decision, never one per row.
    @Test("both row shapes ask the card's decision")
    func cardAsksOnce() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/KiwiVision/"
                        + "KiwiVisionLensAppsCard.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(source.occurrences(of: "ifcontrolsBelow{") == 1)
        #expect(source.occurrences(of: "LensAppRowFit(names:") == 1)
        #expect(
            source.contains("lens.apps.compactMap{controlWidths[$0]}.max()")
        )
        #expect(!source.contains("ViewThatFits"))
        // Under the name the trash still ends the row.
        #expect(
            source.contains(
                "trashWidth=$0}.frame(maxWidth:controlsBelow?.infinity:nil,"
                    + "alignment:.trailing)"
            )
        )
    }
}
