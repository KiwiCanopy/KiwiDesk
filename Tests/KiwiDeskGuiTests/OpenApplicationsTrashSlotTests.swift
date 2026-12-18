import AppKit
import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk

/// A rule row's trash keeps ONE width whichever form it draws, and
/// a trash-less row beside trash rows holds that width, so a
/// card's trailing reach and key columns line up — the Open
/// applications card's KiwiDesk rows once sat one trash-width off.
///
/// Main-actor spend: six `NSHostingView` fitting sizes, once.
@Suite("Rule trash column width", .tags(.census))
@MainActor
struct OpenApplicationsTrashSlotTests {
    private func width(_ view: some View) -> CGFloat {
        NSHostingView(rootView: view).fittingSize.width
    }

    private var shared: RuleReachReading {
        RuleReachReading(
            editing: "A",
            loaded: "A",
            profiles: ["A", "B"],
            unreadable: [],
            shared: true,
            hasShared: true,
            users: ["A", "B"],
            own: [:],
            ownIsShared: [],
            leftOut: []
        )
    }

    /// The column holds both trash forms at their own width: the
    /// shared form's menu, the widest, fills it exactly, so the
    /// number is the menu's and never a guess.
    @Test("the column is the trash forms' own width")
    func oneWidth() {
        let plain = width(AppRuleDeleteButton(help: "x") { _ in }.face)
        let menu = width(
            AppRuleDeleteButton(help: "x", sharedFrom: shared) { _ in }
                .face
        )
        let column = AppRuleDeleteButton.columnWidth
        #expect(plain > 0)
        #expect(plain <= column)
        #expect(menu == column)
        #expect(width(AppRuleDeleteButton.slot) == column)
    }

    /// Every form takes the one fixed width, and the slot is no
    /// control: a hidden item-less menu sized itself narrower than
    /// the trash in a live window, which `fittingSize` above cannot
    /// see (Pocket and Open applications, owner 2026-11-08).
    @Test("the trash column is one fixed width, the slot no control")
    func columnIsFixed() throws {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Common/"
                    + "AppRuleIdentity.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        .split(whereSeparator: \.isWhitespace).joined()
        #expect(source.contains("face.frame(width:Self.columnWidth)}"))
        #expect(
            source.contains(
                "staticvarslot:someView{"
                    + "Color.clear.frame(width:columnWidth,height:1)"
            )
        )
    }

    private func source(_ name: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Keybindings"
            )
            .appendingPathComponent(name)
        let text = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        return text.split(whereSeparator: \.isWhitespace).joined()
    }

    /// The Shortcuts page asks once, and a trash-less row ends in
    /// the slot right after its key field, where a trash stands, so
    /// every segment's keys share one column (#3491); no card asks
    /// again, two writers being how Built-in once split from Pocket.
    @Test("the Shortcuts page asks once; a trash-less row holds the slot")
    func pageRowsHoldTheSlot() throws {
        let page = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Sections/ShortcutsSection.swift"
            )
        let section = SourceScan.stripComments(
            try String(contentsOf: page, encoding: .utf8)
        )
        .split(whereSeparator: \.isWhitespace).joined()
        #expect(
            section.contains(
                ".environment(\\.shortcutsSegment,segment)"
                    + ".environment(\\.keybindingReservesTrashSlot,true)"
            )
        )
        var writers: [String] = []
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        for file in try SourceScan.censusSources(under: root) {
            let text = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            .split(whereSeparator: \.isWhitespace).joined()
            let count =
                text.components(
                    separatedBy: ".environment(\\.keybindingReservesTrashSlot"
                ).count - 1
            if count > 0 { writers.append(file.lastPathComponent) }
        }
        #expect(writers == ["ShortcutsSection.swift"])
        let row = try source("KeybindingNavRow.swift")
        #expect(
            row.contains(
                "onClear:clear)ifreservesTrashSlot{"
                    + "AppRuleDeleteButton.slot}}"
            )
        )
        #expect(
            row.contains(
                "@Environment(\\.keybindingReservesTrashSlot)"
                    + "privatevarreservesTrashSlot"
            )
        )
    }

    /// A setting row in a card with trash rows holds the slot too,
    /// so its control ends where the recorders do (#2922).
    @Test("a setting row holds the slot when its card asks")
    func settingRowHoldsTheSlot() {
        let row = ShortcutSettingRow(title: "x", help: "x") {
            Text("x")
        }
        let bare = width(row)
        let held = width(
            row.environment(\.keybindingReservesTrashSlot, true)
        )
        let slot = width(AppRuleDeleteButton.slot)
        #expect(slot > 0)
        #expect(held - bare >= slot)
    }
}
