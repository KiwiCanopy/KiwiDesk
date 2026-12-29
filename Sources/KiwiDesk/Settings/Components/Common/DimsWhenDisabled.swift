import SwiftUI

/// The one dim of a greyed row (#4432): what Settings draws itself
/// (words, readouts, pictures, its own controls) fades while
/// `isEnabled` is false. macOS fades a disabled native control by
/// itself, so put this on no view that holds one, and never on a row.
/// Nested, only the outermost fades.
struct DimsWhenDisabled: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isInsideDim) private var alreadyDimmed

    func body(content: Content) -> some View {
        content
            // A literal: `SilentDimTests` reads no named fade.
            .opacity(!isEnabled && !alreadyDimmed ? 0.5 : 1)
            .environment(\.isInsideDim, alreadyDimmed || !isEnabled)
    }
}

extension View {
    /// Fades drawn content while it is disabled (`DimsWhenDisabled`).
    func dimsWhenDisabled() -> some View {
        modifier(DimsWhenDisabled())
    }
}

private struct InsideDimKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True under a view that already fades as disabled.
    fileprivate var isInsideDim: Bool {
        get { self[InsideDimKey.self] }
        set { self[InsideDimKey.self] = newValue }
    }
}
