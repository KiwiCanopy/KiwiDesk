import KiwiDeskCore
import SwiftUI

/// A Space's settings, open in place under its row (#4152): the row's
/// plate grows, one Space at a time, and Escape closes it.
extension SpacesSection {
    /// The row's reveal anchor — a link from Simple lands here.
    static func anchor(_ id: SpaceID) -> String {
        "spaces.row.\(id.raw)"
    }

    /// The scroll target of a row's line, which keeps its height as
    /// the row opens.
    static func line(_ id: SpaceID) -> String {
        "spaces.line.\(id.raw)"
    }

    /// The room an opened row asks for under its line: its caption
    /// and first rows.
    static let settingsRoom: CGFloat = 250

    /// Opens or closes a Space's settings from its row, whose line
    /// stays where it was, or moves up until the settings show.
    func toggleSettings(_ space: SpaceID) {
        let opens = model.nav.openSpace != space
        let anchor = places.lines[space]?.anchor(
            swapping: model.nav.openSpace != nil,
            room: Self.settingsRoom + SettingsMetrics.savePillClearance
        )
        let named = model.toggleSpaceSettings(space, reduceMotion)
        guard opens, let named, let anchor else { return }
        settingsScroll = OpeningRowScroll(
            line: Self.line(named),
            anchor: anchor
        )
    }

    /// The settings under an open row's line.
    func spaceSettings(_ space: SpaceID) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsTheme.hairlineSubtle.frame(height: 1)
                .padding(.horizontal, SpaceRowFit.inset)
            SpaceOverrideRows(
                model: model,
                space: space,
                pendingResetAll: $pendingResetAll
            )
            .padding(SpaceRowFit.inset)
        }
        .background { escapeRoute(space) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(SpaceCustomizeButton.label(space))
    }

    /// Escape closes the settings. A button, since `.onExitCommand`
    /// needs focus a click leaves nowhere.
    private func escapeRoute(_ space: SpaceID) -> some View {
        Button(L("footer.cancel", "Cancel")) {
            // Read before the field gives its focus up.
            let keyboard = SettingsInputSource.movesFocus
            let closed = model.toggleSpaceSettings(space, reduceMotion)
            if keyboard { customizeFocus = closed }
        }
        .keyboardShortcut(.cancelAction)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    /// Holds an opening row's line in place (`OpeningRowScroll`).
    func hold(_ scroll: OpeningRowScroll?, _ proxy: ScrollViewProxy) {
        guard let scroll else { return }
        let space = model.nav.openSpace
        places.holding?.cancel()
        places.holding = scroll.hold(proxy, reduceMotion: reduceMotion) {
            space != nil && model.nav.openSpace == space
        }
    }

    /// A drag closes the open settings, whose height would feed its
    /// midpoints. The rows under them move up beneath the pointer, so
    /// the drag, paused as it lifted (`dragHandle`), waits for the page
    /// to settle, then counts from there.
    func closeForDrag(
        of space: SpaceID?,
        _ proxy: ScrollViewProxy
    ) async {
        guard let space else { return }
        guard model.nav.openSpace != nil else {
            reorder.resume(shiftedBy: 0)
            return
        }
        places.holding?.cancel()
        let place = places.lines[space]
        model.closeSpaceSettings()
        if let anchor = place?.anchor(swapping: true, room: 0) {
            proxy.scrollTo(Self.line(space), anchor: anchor)
        }
        try? await Task.sleep(
            nanoseconds: SettingsReveal.nanoseconds(SettingsReveal.settle)
        )
        guard !Task.isCancelled else { return }
        reorder.resume(
            shiftedBy: (places.lines[space]?.top ?? 0) - (place?.top ?? 0)
        )
    }
}

/// Where each row's line stands in the page's viewport, read as a row
/// opens or a drag closes one, and the scroll that holds one.
@MainActor
final class SpaceRowPlaces {
    var lines: [SpaceID: OpeningRowPlace] = [:]
    /// The scroll holding an opening row's line.
    var holding: Task<Void, Never>?
}
