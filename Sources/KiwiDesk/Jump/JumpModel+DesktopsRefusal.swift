import Foundation
import KiwiDeskCore

/// What swells for a beat at a Spaces-side refusal (#3170): the window
/// a carry block refuses, otherwise the line.
enum DesktopsSwell: Equatable {
    case window(WindowID)
    case place(DesktopsPlace)
}

/// The Spaces side's refusals, shown in the footer (#3170): the
/// reason stays until the next key, click or selection change, with
/// no timer, and the refused thing swells as a refused Windows row
/// does. Sound and VoiceOver stay on `onRefuse`.
extension JumpModel {
    func refuseDesktops(_ text: String, swelling swell: DesktopsSwell?) {
        desktops?.refusal = text
        desktops?.swell = swell
        noteRefusal(text)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            [weak self] in
            guard self?.desktops?.swell == swell else { return }
            self?.desktops?.swell = nil
        }
    }

    /// Swells the line a refusal of no window names.
    func refuseDesktops(_ text: String) {
        refuseDesktops(
            text,
            swelling: desktops?.state.place.map { .place($0) }
        )
    }

    /// Ends a shown refusal; the next input calls it first.
    func endDesktopsRefusal() {
        if desktops?.refusal != nil { desktops?.refusal = nil }
    }
}
