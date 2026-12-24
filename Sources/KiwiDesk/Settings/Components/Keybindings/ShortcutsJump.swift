import Foundation
import SwiftUI

/// A group the Built-in part's jump chips lead to (#1520, #3184),
/// in page order; no other part draws chips. Layers and Modifier
/// keys take no chip: they scope or precede the groups below rather
/// than being destinations. macOS Desktops takes one only while its
/// section draws (#2655).
enum ShortcutsJumpGroup: CaseIterable, Hashable, Sendable {
    case showHide
    case focus
    case moveWindows
    case macosDesktops
    case layout
    case sizeFloat
    case pocket

    /// The group's own title control: its text is the chip's
    /// label, and its id both the card's scroll anchor and the key
    /// its card reports its frame under, so one key names all
    /// three.
    @MainActor var control: SettingsControl {
        switch self {
        case .showHide: return SettingsCatalog.shortcuts.showHideKeys
        case .focus: return SettingsCatalog.shortcuts.focusKeys
        case .moveWindows: return SettingsCatalog.shortcuts.moveWindows
        case .macosDesktops:
            return SettingsCatalog.shortcuts.desktopsSection
        case .layout: return SettingsCatalog.shortcuts.layoutKeys
        case .sizeFloat: return SettingsCatalog.shortcuts.sizeFloat
        case .pocket: return SettingsCatalog.shortcuts.pocketCard
        }
    }

    /// The census container the chip leads to.
    var container: SettingsContainer {
        switch self {
        case .showHide: return .showHide
        case .focus: return .focus
        case .moveWindows: return .moveWindows
        case .macosDesktops: return .macosDesktops
        case .layout: return .layout
        case .sizeFloat: return .sizeAndFloat
        case .pocket: return .pocket
        }
    }

    /// The chips drawn: a drawer or section not drawn has nowhere
    /// to jump, so its chip is left out rather than greyed (#2544,
    /// #2655).
    /// So is a chip whose card the filter emptied (#4152).
    static func shown(
        desktopsDrawn: Bool,
        filter: ShortcutsFilter = .off
    ) -> [ShortcutsJumpGroup] {
        allCases.filter {
            ($0 != .macosDesktops || desktopsDrawn)
                && filter.shows(ShortcutsPagePart($0))
        }
    }
}

/// The page's measured geometry, in the scroll viewport's space:
/// `minY` 0 is the bar's lower edge.
struct ShortcutsJumpPage: Equatable {
    /// Section cards by catalog anchor id.
    var sections: [String: CGRect] = [:]
    var content: CGRect?
    var viewport: CGRect?
}

/// A clicked chip, kept marked until the user scrolls: a group
/// near the end may never bring its header to the bar.
struct ShortcutsJumpHold: Equatable {
    let group: ShortcutsJumpGroup
    /// The scroll offset moving before this is the jump's own
    /// scroll.
    let until: Date
    /// Where the jump's scroll left the content's top: the last
    /// offset seen inside the window.
    private(set) var landed: CGFloat?

    init(
        _ group: ShortcutsJumpGroup,
        at now: Date,
        offset: CGFloat?
    ) {
        self.group = group
        until = now.addingTimeInterval(
            SettingsReveal.scroll + SettingsReveal.settle + 0.2
        )
        landed = offset
    }

    /// The hold a measurement at `now` leaves standing. Only a
    /// scroll releases it: the content's top moving off where the
    /// jump landed, once the jump's own scroll is over. A banner
    /// or a growing row moves cards, never that offset.
    func surviving(
        offset: CGFloat?,
        at now: Date
    ) -> ShortcutsJumpHold? {
        var next = self
        guard now > until else {
            next.landed = offset ?? landed
            return next
        }
        guard let offset, let landed else {
            next.landed = offset ?? landed
            return next
        }
        return abs(offset - landed) > 0.5 ? nil : self
    }
}

/// What the pinned bar reads off the page: which group is
/// current and whether content has slid under the bar.
struct ShortcutsJumpReading: Equatable {
    var marked: ShortcutsJumpGroup?
    var underlapped = false

    /// How far below the bar a header may sit and still count as
    /// the one under it — the slack a jump's landing may leave.
    static let reach: CGFloat = 24

    /// A held chip wins; at the end of a scroll, the last group;
    /// otherwise the last group whose header has reached the bar,
    /// and the first until one has, whatever sits above it. A chip
    /// is marked at every scroll position (#3431).
    @MainActor static func read(
        _ page: ShortcutsJumpPage,
        holding hold: ShortcutsJumpGroup? = nil
    ) -> ShortcutsJumpReading {
        var reading = ShortcutsJumpReading()
        reading.underlapped = (page.content?.minY ?? 0) < 0
        let drawn = ShortcutsJumpGroup.allCases.compactMap {
            group -> (ShortcutsJumpGroup, CGRect)? in
            page.sections[group.control.id].map { (group, $0) }
        }
        if let hold {
            reading.marked = hold
        } else if atEnd(page) {
            reading.marked = drawn.last?.0
        } else if let current = drawn.last(where: {
            $0.1.minY <= reach
        }) {
            reading.marked = current.0
        } else {
            reading.marked = drawn.first?.0
        }
        return reading
    }

    /// Scrolled to the bottom of content taller than the viewport.
    private static func atEnd(_ page: ShortcutsJumpPage) -> Bool {
        guard let content = page.content, let viewport = page.viewport
        else { return false }
        return content.minY < 0 && content.maxY <= viewport.maxY + 1
    }
}

/// The page geometry, a held chip and the bar's reading. Held
/// in the section's `@State` and read by `ShortcutsJumpBar`
/// alone, so a changed reading re-renders the bar and never the
/// page under it (#1520); geometry writes notify nobody.
@MainActor
@Observable
final class ShortcutsJumpTracker {
    /// Kept out of the macro's tracking, so `publish` alone
    /// decides when the bar is notified.
    @ObservationIgnored private var published = ShortcutsJumpReading()
    @ObservationIgnored private var page = ShortcutsJumpPage()
    @ObservationIgnored private var hold: ShortcutsJumpHold?

    var reading: ShortcutsJumpReading {
        access(keyPath: \.reading)
        return published
    }

    func sections(_ frames: [String: CGRect], at now: Date = Date()) {
        page.sections = frames
        moved(at: now)
    }

    func slots(
        _ frames: [ShortcutsJumpSlot: CGRect],
        at now: Date = Date()
    ) {
        page.content = frames[.content]
        page.viewport = frames[.viewport]
        moved(at: now)
    }

    func jump(to group: ShortcutsJumpGroup, at now: Date = Date()) {
        hold = ShortcutsJumpHold(
            group,
            at: now,
            offset: page.content?.minY
        )
        publish(ShortcutsJumpReading.read(page, holding: group))
    }

    private func moved(at now: Date) {
        hold = hold?.surviving(offset: page.content?.minY, at: now)
        publish(ShortcutsJumpReading.read(page, holding: hold?.group))
    }

    /// The preferences re-measure on every scroll frame, so an
    /// unchanged reading notifies nobody
    /// (`ShortcutsJumpInvalidationTests`).
    private func publish(_ next: ShortcutsJumpReading) {
        guard published != next else { return }
        withMutation(keyPath: \.reading) { published = next }
    }
}

/// The page's own two measured places.
enum ShortcutsJumpSlot: Hashable, Sendable {
    case content
    case viewport
}

/// The measured content and viewport frames.
struct ShortcutsJumpFrames: PreferenceKey {
    static let defaultValue: [ShortcutsJumpSlot: CGRect] = [:]

    static func reduce(
        value: inout [ShortcutsJumpSlot: CGRect],
        nextValue: () -> [ShortcutsJumpSlot: CGRect]
    ) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Reports this view's frame in the scroll viewport's space.
    func shortcutsJumpSlot(_ slot: ShortcutsJumpSlot) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: ShortcutsJumpFrames.self,
                    value: [
                        slot: proxy.frame(
                            in: .named(SettingsSectionFrames.space)
                        )
                    ]
                )
            }
        }
    }
}
