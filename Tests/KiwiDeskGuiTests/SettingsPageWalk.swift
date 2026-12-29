import AppKit
import Combine
import SwiftUI

@testable import KiwiDesk
@testable import KiwiDeskCore

/// One Settings page mounted as the window mounts it, its drawers
/// opened through the search's own reveal and measured (#4152 ▸ lane
/// 8e). `EveryPageFitsTests` walks every page with it.
@MainActor
final class SettingsPageWalk {
    /// Tall enough that a lazy page builds every row.
    static let height: CGFloat = 9000

    private final class Reveal: ObservableObject {
        @Published var target: String?
    }

    private struct Page: View {
        let model: SettingsModel
        let destination: SettingsDestination
        @ObservedObject var reveal: Reveal

        var body: some View {
            SettingsView(model: model).detail(destination)
                .environment(\.settingsRevealTarget, reveal.target)
                // The column has the scroll bar taken off already; a
                // legacy one would bound some pages' content again and
                // hide a row too wide.
                .environment(\.scrollerStyleForced, .overlay)
                .environmentObject(LocalizationManager.shared)
        }
    }

    private let reveal = Reveal()
    private let window: NSWindow
    private let host: NSHostingView<AnyView>
    let destination: SettingsDestination

    init(
        _ destination: SettingsDestination,
        model: SettingsModel,
        width: CGFloat
    ) {
        self.destination = destination
        // A lazy stack takes the width it is offered, whatever its rows
        // need, and would hide one too wide.
        if destination == .shortcuts { model.nav.shortcutsWholePage = true }
        host = NSHostingView(
            rootView: AnyView(
                Page(model: model, destination: destination, reveal: reveal)
            )
        )
        // Never the content's size: a page wider than the column must
        // stay in it, as in the window.
        host.sizingOptions = []
        window = NSWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: width,
                height: Self.height
            ),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        settle()
    }

    /// The content goes too: a closed window's page still answers its
    /// model, and opened the next page's drawer from behind.
    func close() {
        host.rootView = AnyView(EmptyView())
        host.layoutSubtreeIfNeeded()
        window.contentView = nil
        window.close()
    }

    var view: NSView { host }

    /// The page's document: a row too wide for the page widens it.
    var document: CGSize {
        pageScroll?.documentView?.frame.size ?? .zero
    }

    /// Opens every drawer the page declares but `skipping`, one reveal
    /// after another; answers those that drew nothing more.
    func openDrawers(skipping: Set<String> = []) -> Set<String> {
        var shut: Set<String> = []
        for (drawer, child) in Self.drawers(of: destination)
        where !skipping.contains(drawer) {
            let before = document.height
            reveal.target = child
            if !settle(until: { self.document.height >= before + 12 }) {
                shut.insert(drawer)
            }
        }
        // The last drawer's own rows.
        if reveal.target != nil { settle() }
        return shut
    }

    /// Each drawer with a control inside it, by the drawer's own key.
    static func drawers(
        of destination: SettingsDestination
    ) -> [(drawer: String, child: String)] {
        var seen: Set<String> = []
        return SettingsCatalog.entries(of: destination).compactMap {
            guard let parent = $0.parent, seen.insert(parent.id).inserted
            else { return nil }
            return (parent.id, $0.control.id)
        }
    }

    /// Lays the page out and lets it answer, at most four times; stops
    /// at `done`, and answers whether it held. A turn handles what is
    /// already due and waits for nothing: time spent here is spent by
    /// every page in every catalog (#4478).
    @discardableResult
    private func settle(until done: () -> Bool = { false }) -> Bool {
        for _ in 0..<4 {
            host.layoutSubtreeIfNeeded()
            if done() { return true }
            RunLoop.main.run(until: Date())
        }
        return done()
    }

    /// The page's own scroll view: the tallest, never a strip's.
    private var pageScroll: NSScrollView? {
        var found: [NSScrollView] = []
        func collect(_ view: NSView) {
            if let scroll = view as? NSScrollView { found.append(scroll) }
            view.subviews.forEach(collect)
        }
        collect(host)
        return found.max { $0.frame.height < $1.frame.height }
    }
}
