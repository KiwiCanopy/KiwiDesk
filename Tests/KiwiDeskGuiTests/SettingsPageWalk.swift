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

    func close() { window.close() }

    var view: NSView { host }

    /// The page's document: a row too wide for the page widens it.
    var document: CGSize {
        pageScroll?.documentView?.frame.size ?? .zero
    }

    /// The least width the page takes, what stands above its scroll
    /// view included.
    var leastWidth: CGFloat { host.fittingSize.width }

    /// Opens every drawer the page declares, one reveal after another;
    /// answers those that drew nothing more.
    func openDrawers() -> Set<String> {
        var shut: Set<String> = []
        for (drawer, child) in Self.drawers(of: destination) {
            let before = document.height
            reveal.target = child
            settle()
            if document.height < before + 12 { shut.insert(drawer) }
        }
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

    private func settle() {
        for _ in 0..<4 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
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
