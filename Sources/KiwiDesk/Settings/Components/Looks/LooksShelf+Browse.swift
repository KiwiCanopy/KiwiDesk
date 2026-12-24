import AppKit
import KiwiDeskCore
import SwiftUI

/// My looks' three buttons (#1740). Each draws one word, since the
/// full names outgrow the narrowest column in several catalogs
/// (`LookCardFitTests` ▸ `headerFits`); hover and VoiceOver give them.
extension LooksShelf {
    /// Browse looks…: the gallery's site page in the browser.
    var browseButton: some View {
        headerButton(
            Self.browseShort,
            full: L("looks.browse", "Browse looks…"),
            systemImage: "square.grid.2x2"
        ) {
            NSWorkspace.shared.open(SupportLinks.looks)
        }
    }

    var importButton: some View {
        headerButton(
            Self.importShort,
            full: nil,
            systemImage: "square.and.arrow.down"
        ) {
            importLook()
        }
    }

    /// One header button; `full` is its name where it draws less.
    func headerButton(
        _ short: String,
        full: String?,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(short, systemImage: systemImage)
        }
        .settingsActionButton()
        .controlSize(.small)
        .fixedSize()
        .accessibilityLabel(full ?? short)
        .help(full ?? "")
    }

    static var browseShort: String { L("looks.browse.short", "Browse…") }
    static var importShort: String { L("looks.import", "Import…") }
    static var shareShort: String { L("looks.share.short", "Share…") }
}
