import SwiftUI

/// Where the line of a row that opens in place stands in the page's
/// viewport, read as the row opens (#4152).
struct ShortcutRowPlace: Equatable {
    var top: CGFloat
    var height: CGFloat
    var viewport: CGFloat

    /// Where the page scrolls the line as its row opens: where it
    /// was, or as far up as a well needs to show whole, clear of the save
    /// pill. Nil leaves the page alone.
    func anchor(
        swapping: Bool,
        room: CGFloat = LuaWell.room + SettingsMetrics.savePillClearance
    ) -> UnitPoint? {
        let free = viewport - height
        guard free > 0 else { return nil }
        let target = max(0, min(top, free - room))
        guard swapping || target != top else { return nil }
        return UnitPoint(x: 0, y: target / free)
    }
}

/// The scroll target of a Personal row's line, which keeps its height
/// as the row opens; the row's own id spans what opened too.
enum ShortcutRowLine {
    static func target(_ row: UUID) -> String {
        "shortcut.line.\(row.uuidString)"
    }
}

/// One scroll asked of the page for an opening row; a fresh `token`
/// each time, so the same row can ask twice.
struct ShortcutRowScroll: Equatable {
    let line: String
    let anchor: UnitPoint
    private let token = UUID()

    init(line: String, anchor: UnitPoint) {
        self.line = line
        self.anchor = anchor
    }
}

extension View {
    func readsRowPlace(
        _ read: @escaping (ShortcutRowPlace) -> Void
    ) -> some View {
        onGeometryChange(for: ShortcutRowPlace?.self) { proxy in
            guard let page = proxy.bounds(of: .scrollView) else { return nil }
            return ShortcutRowPlace(
                top: proxy.frame(in: .scrollView).minY,
                height: proxy.size.height,
                viewport: page.height
            )
        } action: { place in
            if let place { read(place) }
        }
    }
}
