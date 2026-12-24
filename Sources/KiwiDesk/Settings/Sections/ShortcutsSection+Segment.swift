import KiwiDeskCore
import SwiftUI

/// The pinned line over the Shortcuts page: the segmented control
/// (#3184) at the leading edge and the filter at the trailing one,
/// which keeps the control apart from Built-in's chips (#4152,
/// amending #3184's centred control).
extension ShortcutsSection {
    func topLine(_ proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 12) {
            segmentControl(proxy)
            filterField
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(maxWidth: topLineRoom, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SettingsMetrics.paneInset)
        .padding(.top, 4)
        .padding(.bottom, segment == .builtIn ? 0 : 10)
    }

    /// The cards' width, so the filter ends where they do (#3491).
    private var topLineRoom: CGFloat {
        scrollerBound.map { $0 - 2 * SettingsMetrics.paneInset }
            ?? .infinity
    }

    private func segmentControl(_ proxy: ScrollViewProxy) -> some View {
        SegmentedPicker(
            spokenLabel: SettingsDestination.shortcuts.title,
            reservesWeight: true,
            selection: segmentBinding(proxy),
            options: ShortcutsSegment.allCases.map { ($0.title, $0) }
        )
        .fixedSize()
    }

    private func segmentBinding(
        _ proxy: ScrollViewProxy
    ) -> Binding<ShortcutsSegment> {
        Binding(get: { segment }, set: { show($0, proxy: proxy) })
    }

    /// The user's pick, which opens the part at its top: the page's
    /// one scroll view is kept across parts, so the offset would
    /// carry over.
    func show(_ picked: ShortcutsSegment, proxy: ScrollViewProxy) {
        guard picked != segment else { return }
        proxy.scrollTo(Self.pageTop, anchor: .top)
        model.nav.shortcutsSegment = picked
    }
}

private struct ShortcutsSegmentKey: EnvironmentKey {
    static let defaultValue: ShortcutsSegment? = nil
}

extension EnvironmentValues {
    /// The Shortcuts page's part a row is drawn in, nil off that
    /// page (#3184): a conflict naming a row of the other part
    /// links to it (`RecorderCoordinator.segmentHolding`), and
    /// `LayersCard` draws open on `.personal` alone, nil taking
    /// Built-in's collapsible shape.
    var shortcutsSegment: ShortcutsSegment? {
        get { self[ShortcutsSegmentKey.self] }
        set { self[ShortcutsSegmentKey.self] = newValue }
    }
}
