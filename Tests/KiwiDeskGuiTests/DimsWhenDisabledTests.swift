import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A greyed row reads as one dim (#4432): its label and its control
/// both fade, and neither fades twice. Main-actor spend: small
/// off-screen renders of the shared rows, in light and dark.
@Suite("A greyed row dims once (#4432)", .serialized)
@MainActor
struct DimsWhenDisabledTests {
    private static let size = CGSize(width: 460, height: 60)

    /// How much ink `view` draws in all.
    private func ink<V: View>(
        _ view: V,
        _ appearance: NSAppearance.Name
    ) throws -> Double {
        try pixels(view, appearance).reduce(0, +)
    }

    /// Each pixel's distance from the ground.
    private func pixels<V: View>(
        _ view: V,
        _ appearance: NSAppearance.Name
    ) throws -> [Double] {
        let host = NSHostingView(
            rootView:
                view
                .frame(
                    width: Self.size.width,
                    height: Self.size.height,
                    alignment: .topLeading
                )
                .background(appearance == .darkAqua ? .black : .white)
        )
        host.appearance = NSAppearance(named: appearance)
        host.frame = CGRect(origin: .zero, size: Self.size)
        for _ in 0..<3 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date())
        }
        let bitmap = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(Self.size.width),
                pixelsHigh: Int(Self.size.height),
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        )
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let data = try #require(bitmap.bitmapData)
        let ground = appearance == .darkAqua ? 0.0 : 255.0
        var ink: [Double] = []
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                let at = y * bitmap.bytesPerRow + x * 4
                let level =
                    (Double(data[at]) + Double(data[at + 1])
                        + Double(data[at + 2])) / 3
                ink.append(abs(level - ground))
            }
        }
        return ink
    }

    /// The part of `view`'s ink a grey leaves.
    private func left<V: View>(
        _ view: V,
        _ appearance: NSAppearance.Name
    ) throws -> Double {
        let live = try ink(view, appearance)
        #expect(live > 1000, "the row drew nothing")
        return try ink(view.modifier(GreyOut(active: true)), appearance)
            / live
    }

    private let appearances: [NSAppearance.Name] = [.aqua, .darkAqua]

    @Test("the shared rows fade once")
    func rowsFadeOnce() throws {
        let rows: [(String, AnyView)] = [
            (
                "label",
                AnyView(SettingsRowLabel(label: "Border width", help: nil))
            ),
            (
                "toggle",
                AnyView(ToggleRow(label: "Glow", isOn: .constant(false)))
            ),
            (
                "slider",
                AnyView(PtSlider(label: "Width", value: .constant(40)))
            ),
            (
                "strip",
                AnyView(
                    ChoiceStripRow(
                        label: "Fit",
                        selection: .constant(0),
                        options: [("Hug", 0), ("Full", 1)]
                    )
                )
            ),
            (
                "stepper",
                AnyView(
                    StepperRow(
                        label: "Extra",
                        value: .constant(4),
                        in: 0...9,
                        suffix: "pt"
                    )
                )
            ),
            (
                "menu",
                AnyView(
                    DropdownRow(label: "Order", spokenValue: "First") {
                        Picker("", selection: .constant(0)) {
                            Text("First").tag(0)
                        }
                    }
                )
            ),
            (
                "color",
                AnyView(
                    HexColorField(label: "Fill", hex: .constant("#808080"))
                )
            ),
        ]
        for appearance in appearances {
            for (name, row) in rows {
                let kept = try left(row, appearance)
                // macOS alone leaves a checkbox 0.33 of its ink, and
                // a second dim halves that (27.3, 2026-12-28).
                #expect(
                    kept > 0.25 && kept < 0.8,
                    "\(name) keeps \(kept) of its ink, \(appearance.rawValue)"
                )
            }
        }
    }

    /// One leaf left at full ink hides in a row's sum, so this reads
    /// the darkest pixels: words and glyphs, never a plate or a hairline.
    @Test("no drawn part of a greyed row stays lit")
    func everyLeafFades() throws {
        let model = makeTestModel()
        let status = FollowStatus(
            words: "All screens: Auto",
            reset: .init(help: "", spoken: "", action: {})
        )
        let parts: [(String, AnyView)] = [
            ("status", AnyView(FollowStatusLabel(status: status))),
            ("group header", AnyView(SettingsGroupHeader("Two screens"))),
            ("badge", AnyView(BadgeChip(label: "connected"))),
            (
                "emoji",
                AnyView(IconPicker(icon: .constant("\u{1F95D}")))
            ),
            (
                "layout cycle box",
                AnyView(
                    Toggle(isOn: .constant(false)) {
                        LayoutCycleFace(mode: .grid)
                    }
                    .toggleStyle(.checkbox)
                )
            ),
            (
                "shelf row",
                AnyView(
                    ShelfShowRow(
                        model: model,
                        key: .kiwishelf(.pocketVisibility)
                    )
                )
            ),
        ]
        for appearance in appearances {
            for (name, part) in parts {
                let live = try pixels(part, appearance)
                let grey = try pixels(
                    part.modifier(GreyOut(active: true)),
                    appearance
                )
                let strong = live.indices.filter { live[$0] > 110 }
                #expect(!strong.isEmpty, "\(name) drew nothing")
                let lit = strong.filter { grey[$0] > live[$0] * 0.85 }
                #expect(
                    lit.isEmpty,
                    "\(name): \(lit.count) of \(strong.count) stay lit"
                )
            }
        }
    }

    @Test("a dim inside a dim fades once")
    func nestedFadesOnce() throws {
        let text = Text("Border width").foregroundStyle(SettingsTheme.ink)
        for appearance in appearances {
            let once = try ink(
                text.dimsWhenDisabled().disabled(true),
                appearance
            )
            let nested = try ink(
                HStack { text.dimsWhenDisabled() }.dimsWhenDisabled()
                    .disabled(true),
                appearance
            )
            #expect(once == nested)
            #expect(try ink(text, appearance) > once)
            #expect(
                try ink(text.dimsWhenDisabled(), appearance)
                    == ink(text, appearance)
            )
        }
    }
}
