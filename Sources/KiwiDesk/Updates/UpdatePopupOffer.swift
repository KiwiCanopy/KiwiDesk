import AppKit
import Combine
import KiwiDeskCore
import SwiftUI

/// The held offer in the popup (#4305). The close goes through the
/// session, as the window's does: Later before the download, else
/// the popup goes and the work goes on.
@MainActor
final class UpdatePopupOffer: UpdateOfferSurface {
    private let offer: UpdateOffer
    private let session: UpdateSession
    private let host: UpdatePopupHost
    private let seeAll: () -> Void
    private var phaseWatch: AnyCancellable?
    var onSeen: () -> Void = {}
    /// Told once its screen was unplugged and it went with it.
    var onLost: () -> Void = {}

    var isOpen: Bool { host.isOpen(for: self) }
    /// A menu's own level covers it, and nothing else does.
    var isInSight: Bool { isOpen }

    init(
        offer: UpdateOffer,
        session: UpdateSession,
        host: UpdatePopupHost,
        seeAll: @escaping () -> Void
    ) {
        self.offer = offer
        self.session = session
        self.host = host
        self.seeAll = seeAll
    }

    func present() {
        guard !isOpen else { return }
        host.show(
            UpdatePopupView(offer: offer, session: session, seeAll: seeAll),
            height: fittingHeight(),
            for: self,
            onReturn: { [weak session] in session?.pressPrimary() },
            screenGone: { [weak self] in
                self?.hide()
                self?.onLost()
            }
        ) { [weak session] in session?.close() }
        // The footer's lines come and go with the step, not with
        // every downloaded chunk; `$phase` tells before it is set.
        phaseWatch = session.$phase
            .map(\.step)
            .removeDuplicates()
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                host.resize(to: fittingHeight(), for: self)
            }
        onSeen()
    }

    func hide() { close() }

    func close() {
        phaseWatch = nil
        host.close(for: self)
    }

    func announce(_ phase: UpdateWindowPhase) {
        guard let panel = host.window(for: self),
            let text = UpdateWindowFooter.announcement(phase)
        else { return }
        NSAccessibility.post(
            element: panel,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }

    /// The popup's natural height, its middle laid out unscrolled.
    private func fittingHeight() -> CGFloat {
        let probe = NSHostingView(
            rootView: LocaleScopedRoot {
                UpdatePopupView(
                    offer: offer,
                    session: session,
                    seeAll: {},
                    measuring: true
                )
            }
            .environmentObject(LocalizationManager.shared)
        )
        return probe.fittingSize.height
    }
}

/// A check started from the icon, shown where its answer will be
/// (#4305). Closing it cancels the check, as its window does.
@MainActor
final class UpdatePopupCheck: UpdateCheckSurface {
    private let host: UpdatePopupHost
    private let cancel: () -> Void

    init(host: UpdatePopupHost, cancel: @escaping () -> Void) {
        self.host = host
        self.cancel = cancel
    }

    func present() {
        guard !host.isOpen(for: self) else { return }
        let view = UpdatePopupCheckView { [weak self] in self?.cancelled() }
        let probe = NSHostingView(
            rootView: LocaleScopedRoot { view }
                .environmentObject(LocalizationManager.shared)
        )
        host.show(
            view,
            height: probe.fittingSize.height,
            for: self,
            screenGone: { [weak self] in self?.cancelled() }
        ) { [weak self] in self?.cancelled() }
    }

    func close() { host.close(for: self) }

    private func cancelled() {
        withExtendedLifetime(self) {
            close()
            cancel()
        }
    }
}
