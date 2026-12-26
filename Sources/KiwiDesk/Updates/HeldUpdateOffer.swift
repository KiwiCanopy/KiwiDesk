import AppKit

/// What draws a held offer (#4305): the update window, or the popup
/// under the menu bar icon.
@MainActor
protocol UpdateOfferSurface: AnyObject {
    var isOpen: Bool { get }
    /// Up, and not wholly covered.
    var isInSight: Bool { get }
    /// Told when it comes into sight, however the user got to it.
    var onSeen: () -> Void { get set }
    func present()
    /// Takes it off screen and keeps it for the next `present`.
    func hide()
    /// Takes it down for good, answering nothing.
    func close()
    /// Speaks a phase Sparkle moved to on its own.
    func announce(_ phase: UpdateWindowPhase)
}

/// The one offer KiwiDesk holds, on the one surface that draws it
/// (#4305). Changing the surface keeps the session: the offer, its
/// download and Sparkle's open question move with it.
@MainActor
final class HeldUpdateOffer {
    let offer: UpdateOffer
    let session: UpdateSession
    private(set) var surface: any UpdateOfferSurface
    var onSeen: () -> Void = {}
    /// Whether the user has seen it since it arrived.
    var wasSeen = false

    var isOpen: Bool { surface.isOpen }
    var isInSight: Bool { surface.isInSight }

    init(
        offer: UpdateOffer,
        session: UpdateSession,
        surface: any UpdateOfferSurface
    ) {
        self.offer = offer
        self.session = session
        self.surface = surface
        adopt(surface)
    }

    func present() { surface.present() }
    func hide() { surface.hide() }
    func close() { surface.close() }

    /// Hands the offer to `new`, which `present` puts on screen
    /// before the old surface goes, as `replace` does between slots
    /// (#1849). The old one closes without answering Sparkle.
    func move(
        to new: any UpdateOfferSurface,
        presenting present: () -> Void
    ) {
        let old = surface
        guard old !== new else { return present() }
        old.onSeen = {}
        surface = new
        adopt(new)
        present()
        old.close()
    }

    private func adopt(_ surface: any UpdateOfferSurface) {
        surface.onSeen = { [weak self] in self?.onSeen() }
        session.announce = { [weak surface] in surface?.announce($0) }
    }
}
