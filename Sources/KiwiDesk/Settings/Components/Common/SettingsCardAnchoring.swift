import SwiftUI

extension View {
    /// Collects the scroll markers of the search anchors nested in
    /// a settings card and mounts them at its top, so a hit inside
    /// a shut drawer still scrolls (#610). Every card takes this one
    /// door — `SettingsSection` and `BehaviourCard` (#4152).
    func hoistsNestedRevealAnchors() -> some View {
        modifier(HoistedRevealMarkers())
    }
}

private struct HoistedRevealMarkers: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(HoistedRevealAnchorsKey.self) {
                markers($0)
            }
            .transformPreference(HoistedRevealAnchorsKey.self) {
                $0 = []
            }
    }

    private func markers(_ anchors: [SettingsControl]) -> some View {
        VStack(spacing: 0) {
            ForEach(anchors, id: \.id) { target in
                Color.clear
                    .frame(width: 0, height: 0)
                    .searchScrollAnchor(target)
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .top
        )
        .allowsHitTesting(false)
    }
}
