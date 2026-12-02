import AppKit

/// Rendered item payload for AppBarOverlay (`KiwiCore.barItemText`, #294).
extension AppBarOverlay {
    public struct Item {
        public let id: WindowID
        /// App name for VoiceOver accessibility labeling (#901).
        public let name: String
        /// Display text resolved by driver (`KiwiCore.barItemText`).
        public private(set) var text: String
        public let icon: NSImage?
        /// App Font ligature to render instead of icon (#294).
        public let glyph: String?
        /// Grouped window count shown as badge.
        public let count: Int
        /// The windows the item stands for — its own, or a
        /// collapsed group's — which its menu names (#1518). The
        /// render passes the group (`BarWindowMenuRowsTests`); the
        /// default serves a one-window item.
        public let members: [WindowID]
        /// The title was cut at `title_cap` (Core's verdict, the
        /// hover title's half of "hides text", #1514).
        public private(set) var titleCut: Bool
        /// A float listed after the row's break (#1826): no slot in
        /// the row, so no drag.
        public let floating: Bool
        /// Where the window a click focuses sits (#2234): the dim
        /// and the half-moon read it.
        public let visibility: BarVisibility

        public init(
            id: WindowID,
            name: String = "",
            text: String,
            icon: NSImage?,
            glyph: String? = nil,
            count: Int = 1,
            members: [WindowID]? = nil,
            titleCut: Bool = false,
            floating: Bool = false,
            visibility: BarVisibility = .visible
        ) {
            self.id = id
            self.name = name
            self.text = text
            self.icon = icon
            self.glyph = glyph
            self.count = count
            self.members = members ?? [id]
            self.titleCut = titleCut
            self.floating = floating
            self.visibility = visibility
        }

        /// This item naming its app, never its window's title: a
        /// look card's, which may be shared as a capture (#3719).
        var namingApp: Item {
            var item = self
            item.text = name
            item.titleCut = false
            return item
        }
    }
}

/// Compared by `show` to skip an identical draw (#1901).
extension AppBarOverlay.Item: Equatable {}
