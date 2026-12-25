import KiwiDeskCore
import SwiftUI

/// What each row in Each bar and Pocket says about the value it
/// follows (#4152 ▸ lane 6).
extension SettingsModel {
    /// The Screen or area picker's choice for every screen.
    static var allScreens: String {
        L("kiwishelf.scope.all", "All screens")
    }

    /// `value`'s status for the picked screen or area; empty words
    /// under All screens, which keep the room. A layout's App Bar Show
    /// offers Inherit in its strip (#3618), so it says what Inherit
    /// comes to and never takes a ↺. `row` names the row in the ↺'s
    /// VoiceOver label.
    func followStatus(_ value: ScopedBarValue, row: String) -> FollowStatus {
        guard let scope = activeBarsScope else {
            return FollowStatus(words: "")
        }
        let own = hasOwn(value, on: scope)
        if case .appBarShow(let mode) = value {
            return FollowStatus(words: own ? "" : inherited(mode))
        }
        guard own else { return FollowStatus(words: Self.followsAll) }
        return FollowStatus(
            words: L("kiwishelf.follow.own", "Own value"),
            reset: .init(
                help: L(
                    "kiwishelf.follow.reset",
                    "Follow \u{201C}%1$@\u{201D} again",
                    Self.allScreens
                ),
                spoken: L(
                    "kiwishelf.follow.reset.ax",
                    "%1$@: follow \u{201C}%2$@\u{201D} again",
                    row,
                    Self.allScreens
                ),
                action: { self.clearOwn(value, on: scope) }
            )
        )
    }

    /// "Follows “All screens”": a row's status, and the unsaved
    /// changes' word for an entry that is not there.
    static var followsAll: String {
        L(
            "kiwishelf.follow.all",
            "Follows \u{201C}%1$@\u{201D}",
            allScreens
        )
    }

    /// What Inherit comes to for `mode`: "“All screens”: Auto".
    private func inherited(_ mode: LayoutMode) -> String {
        let shown = barShowBinding(.appBar(mode)).wrappedValue
        return L(
            "kiwishelf.follow.inherited",
            "\u{201C}%1$@\u{201D}: %2$@",
            Self.allScreens,
            AppBarOptions.visibility.first { $0.0 == shown }?.1 ?? ""
        )
    }
}
