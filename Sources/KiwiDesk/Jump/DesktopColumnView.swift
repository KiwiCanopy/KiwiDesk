import AppKit
import KiwiDeskCore
import SwiftUI

/// One screen's Space lines (#1229, #3570), on the panel's own
/// ground (#3164). On a split screen they are grouped under each
/// area's name, the unfiled line last under none (#3572).
struct DesktopColumnView: View {
    let state: DesktopsState
    let screen: Int
    let geometry: DesktopsGeometry
    /// The screen column's width (`DesktopsGeometry.columns`).
    let width: CGFloat
    let icons: [pid_t: NSImage]
    let onPlace: (DesktopsPlace, Int, NSEvent.ModifierFlags) -> Void
    let onWindow: (WindowID, DesktopsPlace, Int, NSEvent.ModifierFlags) -> Void
    let onMore: (DesktopsPlace, Bool) -> Void
    let onDrop: ([WindowID], DesktopsPlace) -> Void
    let onMoveToLineup: (String, DesktopsPlace) -> Void
    let pointer: DesktopsPointer

    private var column: DesktopOverview.Screen {
        state.overview.screens[screen]
    }

    /// The lines, each area's under its header (#3572 ruling 2),
    /// then those in no area.
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(column.areas.indices, id: \.self) { index in
                group(column.areas[index])
            }
            ForEach(loose, id: \.self) { line($0).id(lineID($0)) }
        }
        .padding(.horizontal, DesktopsGeometry.columnInset)
        .frame(width: width, alignment: .top)
    }

    /// The lines no area holds: every line on an unsplit screen,
    /// the unfiled line on a split one.
    private var loose: [Int] {
        column.spaces.indices.filter { column.area(of: $0) == nil }
    }

    /// One area's group: its name, then its lines. The header is no
    /// keyboard stop; VoiceOver hears the name on the group and on
    /// each line, never on the header too.
    private func group(_ area: DesktopOverview.Area) -> some View {
        VStack(alignment: .leading, spacing: DesktopsGeometry.areaGap) {
            Text(DesktopsText.area(area) ?? "")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 4)
                .frame(height: DesktopsGeometry.areaHeight)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(area.lines), id: \.self) {
                    line($0).id(lineID($0))
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(DesktopsText.area(area) ?? "")
    }

    private func lineID(_ line: Int) -> DesktopsScrollID {
        .line(DesktopsPlace(screen: screen, line: line))
    }

    private func line(_ line: Int) -> some View {
        DesktopLineView(
            state: state,
            place: DesktopsPlace(screen: screen, line: line),
            geometry: geometry,
            icons: icons,
            onPlace: onPlace,
            onWindow: onWindow,
            onMore: onMore,
            onDrop: onDrop,
            onMoveToLineup: onMoveToLineup,
            pointer: pointer
        )
    }
}
