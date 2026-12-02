import KiwiDeskCore
import SwiftUI

/// Hosts Core's `LookCardShelfView`, so a look card's bars are the
/// shelf's own drawing, glass included (#3777, #1645); the view
/// scales the screen onto whatever frame the card gives it.
struct LookCardShelfHost: NSViewRepresentable {
    let shelf: LookCardShelfView

    func makeNSView(context: Context) -> LookCardShelfView { shelf }

    func updateNSView(_ view: LookCardShelfView, context: Context) {}
}

/// Hosts Core's `LookCardRingsView`, the ring's own drawing.
struct LookCardRingsHost: NSViewRepresentable {
    let rings: LookCardRingsView

    func makeNSView(context: Context) -> LookCardRingsView { rings }

    func updateNSView(_ view: LookCardRingsView, context: Context) {}
}
