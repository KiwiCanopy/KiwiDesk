import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A setting row's footprint is the recorder's width to the point
/// (#3160): a footprint 4 pt narrower put every setting row's
/// "Applies to" 4 pt right of the key rows' column. `@MainActor` for
/// the renderer; four small renders.
@Suite("Recorder footprint width (#3160)")
@MainActor
struct RecorderFootprintWidthTests {
    /// The rendered width; a plain ground, since a hidden view
    /// alone draws nothing to render.
    private func width<V: View>(_ view: V, sides: RecorderSides?) throws
        -> CGFloat
    {
        let sized = view.background(Color.white)
            .environment(\.recorderSides, sides)
            .fixedSize()
        return try #require(ImageRenderer(content: sized).nsImage)
            .size.width
    }

    @Test("the footprint is the recorder's width, sides or none")
    func footprintMatchesTheField() throws {
        let coordinator = RecorderCoordinator()
        for sides in [nil, RecorderSides(hyperKey: nil)] {
            let field = KeyRecorderField(
                name: "Toggle tiling",
                combo: "ctrl+alt+t",
                reading: nil,
                narrowing: nil,
                onRecord: { _ in },
                sharedFrom: { nil },
                onClear: { _ in }
            )
            .environmentObject(coordinator)
            let footprint = try width(
                KeyRecorderField.footprint,
                sides: sides
            )
            #expect(footprint > 0)
            #expect(try width(field, sides: sides) == footprint)
        }
    }

    /// A gesture's well holds modifiers alone, so it takes one width
    /// per language (#4152 ▸ lane 5): recorded, empty and hidden wells
    /// share it, and it draws every label it can rest on whole.
    @Test("a gesture's well is one width, and its labels fit")
    func gestureWellFits() throws {
        defer { LocalizationManager.shared.select("en") }
        let every: ScrollChord = [
            .hyper, .control, .option, .shift, .command,
        ]
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            let well = GestureChordRecorder.wellWidth
            for label in [
                GestureChordRecorder.noneLabel,
                GestureChordRecorder.holdLabel,
                L("key_recorder.record", "Record"),
                ScrollChordGlyphs.text(every),
            ] {
                let natural = try width(
                    Button {
                    } label: {
                        Text(verbatim: label).monospaced()
                    }
                    .buttonStyle(.bordered),
                    sides: nil
                )
                #expect(natural > 20)
                #expect(natural <= well, "\(code) “\(label)”: \(natural)")
            }
            let footprint = try width(
                GestureChordRecorder.footprint,
                sides: nil
            )
            #expect(
                abs(
                    footprint - well - GestureChordRecorder.clearGap
                        - KeyRecorderField.iconSlotWidth
                ) < 0.6
            )
        }
    }
}
