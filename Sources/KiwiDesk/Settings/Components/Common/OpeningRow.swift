import SwiftUI

/// Where the line of a row that opens in place stands in the page's
/// viewport, read as the row opens (#4152).
struct OpeningRowPlace: Equatable {
    var top: CGFloat
    var height: CGFloat
    var viewport: CGFloat

    /// Where the page scrolls the line as its row opens: where it
    /// was, or as far up as `room` under it needs. Nil leaves the page
    /// alone.
    func anchor(swapping: Bool, room: CGFloat) -> UnitPoint? {
        let free = viewport - height
        guard free > 0 else { return nil }
        let target = max(0, min(top, free - room))
        guard swapping || target != top else { return nil }
        return UnitPoint(x: 0, y: target / free)
    }
}

/// One scroll asked of the page for an opening row; a fresh `token`
/// each time, so the same row can ask twice.
struct OpeningRowScroll: Equatable {
    let line: String
    let anchor: UnitPoint
    private let token = UUID()

    init(line: String, anchor: UnitPoint) {
        self.line = line
        self.anchor = anchor
    }

    /// Holds the line in place, or brings what opened into view, at
    /// the row's own pace. Asked again once the row stands, while
    /// `isOpen`: a page shorter than the window has nowhere to scroll
    /// until then.
    @MainActor
    func hold(
        _ proxy: ScrollViewProxy,
        reduceMotion: Bool,
        while isOpen: @escaping @MainActor () -> Bool
    ) -> Task<Void, Never> {
        let go = { @MainActor in
            withAnimation(SettingsDisclosureMotion.open(reduceMotion)) {
                proxy.scrollTo(line, anchor: anchor)
            }
        }
        go()
        return Task { @MainActor in
            try? await Task.sleep(
                nanoseconds: SettingsReveal.nanoseconds(
                    SettingsDisclosureMotion.duration + SettingsReveal.settle
                )
            )
            guard !Task.isCancelled, isOpen() else { return }
            go()
        }
    }
}

extension View {
    func readsRowPlace(
        _ read: @escaping (OpeningRowPlace) -> Void
    ) -> some View {
        onGeometryChange(for: OpeningRowPlace?.self) { proxy in
            guard let page = proxy.bounds(of: .scrollView) else { return nil }
            return OpeningRowPlace(
                top: proxy.frame(in: .scrollView).minY,
                height: proxy.size.height,
                viewport: page.height
            )
        } action: { place in
            if let place { read(place) }
        }
    }
}
