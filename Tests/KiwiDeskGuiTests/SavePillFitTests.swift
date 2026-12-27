import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The save pill in the narrowest column (#4152 ▸ lane 8e): its buttons
/// stay whole in every catalog, the count goes over them before a word
/// is cut, and only the profile's name shortens.
@Suite("Save pill fits the narrowest column (#4152)", .serialized)
@MainActor
struct SavePillFitTests {
    private static let long = "Test mit einem ziemlich langen Profilnamen"
    private static let column = SettingsShellWidth.narrowestColumn

    private static func model(_ profile: String?) -> SettingsModel {
        let model = makeTestModel()
        model.guiManaged = true
        model.activeProfile = profile
        model.config.settings.gapsGlobal.outer.top += 1
        return model
    }

    /// The pill in a column `width` wide.
    private static func size(
        _ model: SettingsModel,
        _ width: CGFloat
    ) -> CGSize {
        NSHostingController(
            rootView: SettingsFooter(model: model)
                .environmentObject(LocalizationManager.shared)
        )
        .sizeThatFits(in: CGSize(width: width, height: 200))
    }

    @Test("the buttons are whole in any catalog, with and without a copy")
    func buttonsFit() {
        defer { LocalizationManager.shared.select("en") }
        let room = SavePillFit.room(column: Self.column)
        for profile in ["Desk", nil] as [String?] {
            let footer = SettingsFooter(model: Self.model(profile))
            for code in PageFit.codes {
                LocalizationManager.shared.select(code)
                let width = PageFit.natural(footer.actions.font(.callout))
                #expect(width > 100, "\(code) drew nothing")
                #expect(width <= room, "\(code): \(width)")
            }
        }
    }

    @Test("a cut name keeps its floor and leaves the sentence whole")
    func nameKeepsItsFloor() {
        defer { LocalizationManager.shared.select("en") }
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let line = { SettingsFooter.countLine(12, to: $0) }
            let room = SavePillFit.nameRoom(column: Self.column, line: line)
            #expect(room >= SettingsHeaderBar.nameFloor, "\(code): \(room)")
            let name = SavePillFit.name(
                Self.long + Self.long,
                column: Self.column,
                line: line
            )
            #expect(name.contains("…") && name.hasPrefix("Test"))
            #expect(
                SavePillFit.name("Desk", column: Self.column, line: line)
                    == "Desk"
            )
            let drawn = PageFit.natural(Text(line(name)).font(.callout))
            #expect(
                drawn <= SavePillFit.room(column: Self.column),
                "\(code): \(drawn)"
            )
        }
    }

    @Test("the count goes over the buttons only where one line is short")
    func twoLines() {
        defer { LocalizationManager.shared.select("en") }
        LocalizationManager.shared.select("en")
        let short = Self.model("Desk")
        let one = Self.size(short, Self.column)
        #expect(one.height > 25)
        let long = Self.model(Self.long)
        let two = Self.size(long, Self.column)
        #expect(two.height > one.height + 15)
        #expect(Self.size(long, 1200).height == one.height)
        // The room every page ends with is the drawn pill's own.
        #expect(abs(two.height - SavePillFit.twoLineHeight) <= 1)
        LocalizationManager.shared.select("de")
        #expect(Self.size(short, Self.column).height == two.height)
    }

    /// The pill at its tallest, a line on what stays paused under the
    /// count, still clears the page's end.
    @Test("the paused pill fits its room in every catalog")
    func pausedPillFits() throws {
        defer { LocalizationManager.shared.select("en") }
        let core = makeTestCore()
        try core.saveGuiConfig(GuiConfig(), keepingLiveModesExcept: [])
        let model = makeTestModel(core: core)
        model.coreHold = .permissionMissing
        model.config.appRules["com.example.app"] = SpaceID("2")
        #expect(model.primarySaveAction == .saveGlobalsOnly)
        let room = SavePillFit.room(column: Self.column)
        for code in PageFit.codes {
            LocalizationManager.shared.select(code)
            let line = PageFit.natural(
                SettingsFooter(model: model).leadingReadout.font(.callout)
            )
            #expect(line > 150, "\(code) drew no caption")
            #expect(line <= room, "\(code): \(line)")
            let size = Self.size(model, Self.column)
            #expect(
                size.height + SettingsMetrics.savePillLift
                    <= SettingsMetrics.savePillClearance,
                "\(code): \(size.height)"
            )
        }
    }

    /// The mounted pill reads its column and draws the cut name. Its
    /// ideal is the one line, so the whole name would pass this by far.
    @Test("a mounted pill draws the name cut to its column")
    func mountedPillCutsTheName() {
        LocalizationManager.shared.select("en")
        let name = String(repeating: Self.long + " ", count: 6)
        let footer = SettingsFooter(model: Self.model(name))
        let host = NSHostingView(
            rootView: footer.environmentObject(LocalizationManager.shared)
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Self.column, height: 200),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let frame = NSView(frame: window.contentLayoutRect)
        window.contentView = frame
        host.frame = frame.bounds
        frame.addSubview(host)
        for _ in 0..<4 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        let buttons = PageFit.natural(footer.actions.font(.callout))
        let whole = PageFit.natural(Text(name).font(.callout))
        let widest =
            Self.column + buttons + 2 * SavePillLayout.spacing
            + SavePillLayout.bar.width
        #expect(whole > widest, "the name is no test")
        let drawn = host.fittingSize.width
        #expect(drawn > buttons + 100 && drawn <= widest, "\(drawn)")
    }

    /// The popover hangs off the count, so a flip may never rebuild it.
    @Test("both forms are one set of views")
    func oneSetOfViews() throws {
        let source = try ListPagesFitTests.source("SettingsFooter.swift")
        #expect(
            source.contains(
                "SavePillLayout{leadingReadout"
                    + "SettingsTheme.savePillInk.opacity(0.4)actions}"
            )
        )
        #expect(!source.contains("ViewThatFits"))
        let count = try ListPagesFitTests.source(
            "SettingsFooter+Unsaved.swift"
        )
        #expect(count.contains(".accessibilityLabel(whole)"))
    }
}
