import KiwiDeskCore
import SwiftUI

/// Hosts Core's `HostedShelfView`, so a look card's bars are the
/// shelf's own drawing, glass included (#3777, #1645); the view
/// scales the screen onto whatever frame the card gives it.
struct LookCardShelfHost: NSViewRepresentable {
    let shelf: HostedShelfView

    func makeNSView(context: Context) -> HostedShelfView { shelf }

    func updateNSView(_ view: HostedShelfView, context: Context) {}
}

/// Hosts Core's `LookCardRingsView`, the ring's own drawing.
struct LookCardRingsHost: NSViewRepresentable {
    let rings: LookCardRingsView

    func makeNSView(context: Context) -> LookCardRingsView { rings }

    func updateNSView(_ view: LookCardRingsView, context: Context) {}
}
