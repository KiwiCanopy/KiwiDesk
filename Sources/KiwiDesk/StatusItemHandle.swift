import AppKit

/// Menu bar status item injection seam (#565 shape): production
/// default stays the live system item, tests inject a fake and
/// never touch `NSStatusBar.system` — never test-detection in
/// production code. The live wrapper stays file-private (sealed
/// by construction); `StatusItemSeamGuardTests` scans the other
/// routes. Widen this protocol rather than reaching around it.
@MainActor
protocol StatusItemHandle: AnyObject {
    var button: NSStatusBarButton? { get }
    var menu: NSMenu? { get set }
    /// The icon was pressed while it carries no menu (#4305).
    var onPress: () -> Void { get set }
    /// The system ended the press's highlight on its own, as an
    /// accessibility press on an open icon does.
    var onPressEnded: () -> Void { get set }
    /// Whether that highlight is up. No further left press reaches
    /// `onPress` while it is (macOS 27.3); false before macOS 27.
    var pressRuns: Bool { get }
    /// Draws the icon as open, or not.
    func setPopupShown(_ shown: Bool)
}
