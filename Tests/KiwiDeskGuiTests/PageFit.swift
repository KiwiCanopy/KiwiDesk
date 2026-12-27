import AppKit
import SwiftUI

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Measures a Settings page or a part of one at the narrowest column
/// the least window leaves (#4152). `DrawnPagesFitTests` ▸
/// `measureSeesAnOverflow` is its control.
@MainActor
enum PageFit {
    /// The narrowest page column beside an always-visible scroll bar.
    static var column: CGFloat {
        SettingsShellWidth.narrowestColumn - LegacyScrollerGutter.width
    }

    /// A card's inside at that column.
    static var interior: CGFloat {
        SettingsShellWidth.cardInterior(
            page: SettingsShellWidth.narrowestColumn
        )
    }

    static var codes: [String] {
        LocaleCatalog.availableLocales() + ["en"]
    }

    /// The scroll view's document once `page` has settled in the
    /// narrowest column: a row too wide for the page widens it.
    static func document(_ page: some View) -> CGSize {
        let host = NSHostingController(
            rootView: page.frame(width: column, height: 900)
                .environmentObject(LocalizationManager.shared)
        )
        let window = NSWindow(contentViewController: host)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        return settledDocument(host.view)
    }

    static func settledDocument(_ view: NSView) -> CGSize {
        for _ in 0..<5 {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        return vertical(in: view)?.documentView?.frame.size ?? .zero
    }

    /// The page's own scroll view, never a strip's inside it.
    private static func vertical(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap(vertical(in:)).first
    }

    /// The widest word of `text`, which a narrower column breaks
    /// inside. By words, since Japanese and Chinese set no spaces.
    static func widestWord(of text: String, _ font: Font) -> CGFloat {
        var widest: CGFloat = 0
        text.enumerateSubstrings(
            in: text.startIndex...,
            options: .byWords
        ) { word, _, _, _ in
            guard let word else { return }
            widest = max(widest, natural(Text(word).font(font)))
        }
        return widest
    }

    static func natural(_ view: some View) -> CGFloat {
        NSHostingView(
            rootView: view.environmentObject(LocalizationManager.shared)
        ).fittingSize.width
    }
}
