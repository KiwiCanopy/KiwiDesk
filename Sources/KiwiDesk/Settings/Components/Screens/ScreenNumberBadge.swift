import Foundation
import KiwiDeskCore
import SwiftUI

/// A screen card's number (#3647 ▸ lane 2): a pull-down at the start
/// of its header, neutral since the accent is the Main role's, and
/// never truncated.
struct ScreenNumberBadge: View {
    @ObservedObject var model: SettingsModel
    let display: Display

    var body: some View {
        // Nil only for a screen outside a stale draft order.
        if let number = model.screenNumber(of: display) {
            let anyFits = model.anyScreenOrderFits
            ScreenNumberMenu(
                number: number,
                count: model.screenNumberCount,
                label: L("monitor_card.number.ax", "Screen number"),
                fits: {
                    model.screenNumberFits(
                        $0,
                        for: display,
                        anyFits: anyFits
                    )
                },
                pick: { model.useScreenNumber($0, for: display) }
            )
        }
    }

    /// "Screen N".
    static func face(_ number: Int) -> String {
        L("monitor_card.number_badge", "Screen %1$d", number)
    }
}

/// The number pull-down itself, draft-free, so the Screens page and
/// the New Screen Setup window draw one badge (#3648 ▸ owner,
/// 2026-11-30): `number`'s face, and a choice per number that `fits`
/// greys.
struct ScreenNumberMenu: View {
    let number: Int
    let count: Int
    /// The control's VoiceOver name.
    let label: String
    var fits: (Int) -> Bool = { _ in true }
    let pick: (Int) -> Void

    var body: some View {
        let face = ScreenNumberBadge.face(number)
        Menu {
            ScreenNumberChoices(
                number: number,
                count: count,
                fits: fits,
                pick: pick
            )
        } label: {
            Text(face)
        }
        .menuStyle(.borderlessButton)
        .neutralMenuLabel()
        .menuTriggerHover()
        .fixedSize()
        .accessibilityLabel(label)
        .accessibilityValue(face)
    }
}

/// Why a screen holding a number draws whole: the number's split
/// would put an area under the minimum window size there (#3647 ▸
/// no-fit ruling). Its own element, outside any dim.
struct ScreenUnsplitCaption: View {
    let number: Int
    let axis: ScreenAreaCut.Axis

    var body: some View {
        Text(Self.text(number: number, axis: axis))
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    static func text(number: Int, axis: ScreenAreaCut.Axis) -> String {
        switch axis {
        case .sideBySide:
            L(
                "monitor_card.number.unsplit.side_by_side",
                "Screen %1$d\u{2019}s areas would be narrower than the "
                    + "minimum window size here, so this screen isn\u{2019}t "
                    + "split.",
                number
            )
        case .stacked:
            L(
                "monitor_card.number.unsplit.stacked",
                "Screen %1$d\u{2019}s areas would be shorter than the "
                    + "minimum window size here, so this screen isn\u{2019}t "
                    + "split.",
                number
            )
        }
    }
}

/// The badge's items, which the card's menu ends with too: a number
/// for each screen, checkmarked where it is this screen's.
struct ScreenNumberItems: View {
    @ObservedObject var model: SettingsModel
    let display: Display

    var body: some View {
        let anyFits = model.anyScreenOrderFits
        ScreenNumberChoices(
            number: model.screenNumber(of: display),
            count: model.screenNumberCount,
            fits: {
                model.screenNumberFits($0, for: display, anyFits: anyFits)
            },
            pick: { model.useScreenNumber($0, for: display) }
        )
    }
}

/// A choice per number, checkmarked at `number`; a number that does
/// not `fit` greys (#3647).
struct ScreenNumberChoices: View {
    let number: Int?
    let count: Int
    let fits: (Int) -> Bool
    let pick: (Int) -> Void

    var body: some View {
        ForEach(1...max(count, 1), id: \.self) { choice in
            Toggle(
                L("monitor_card.number.use", "Use as Screen %1$d", choice),
                isOn: Binding(
                    get: { number == choice },
                    set: { _ in pick(choice) }
                )
            )
            .disabled(number != choice && !fits(choice))
        }
    }
}
