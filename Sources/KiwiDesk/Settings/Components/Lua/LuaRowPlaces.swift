import SwiftUI

/// Where a Lua row's line stands in the page's viewport, read as a
/// well opens (#4152).
struct LuaRowPlace: Equatable {
    var top: CGFloat
    var height: CGFloat
    var viewport: CGFloat

    /// Where the page scrolls the line as its well opens: where it
    /// was, or as far up as the well needs to show whole, clear of the save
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

/// One scroll asked of the page for an opening well; a fresh `token`
/// each time, so the same row can ask twice.
struct LuaWellScroll: Equatable {
    let line: String
    let anchor: UnitPoint
    private let token = UUID()

    init(line: String, anchor: UnitPoint) {
        self.line = line
        self.anchor = anchor
    }
}

extension View {
    func readsLuaPlace(
        _ read: @escaping (LuaRowPlace) -> Void
    ) -> some View {
        onGeometryChange(for: LuaRowPlace?.self) { proxy in
            guard let page = proxy.bounds(of: .scrollView) else { return nil }
            return LuaRowPlace(
                top: proxy.frame(in: .scrollView).minY,
                height: proxy.size.height,
                viewport: page.height
            )
        } action: { place in
            if let place { read(place) }
        }
    }
}
