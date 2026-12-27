import KiwiDeskCore
import SwiftUI

/// The answer a page's summary line gives, derived from the draft
/// (#678 turn 9, #4152).
@MainActor
enum PageSummary {
    /// Formats current-value summary line for a destination.
    static func subtitle(
        for destination: SettingsDestination,
        model: SettingsModel
    ) -> String {
        let settings = model.mainScreenSettings
        switch destination {
        case .spaces:
            return L(
                "page_summary.spaces.subtitle",
                "%1$d Spaces · %2$d layouts in use",
                model.config.spaces.count,
                layoutsInUse(model)
            )
        case .gapsAndBorders:
            let outer = Int(settings.gapsGlobal.outer.top)
            let inner = Int(
                settings.gapsGlobal.inner.horizontal
            )
            if settings.borderStyle.enabled {
                return L(
                    "page_summary.gaps.subtitle",
                    "Outer %1$d · inner %2$d · border %3$d pt",
                    outer,
                    inner,
                    Int(settings.borderStyle.width)
                )
            }
            return L(
                "page_summary.gaps.subtitle_border_off",
                "Outer %1$d · inner %2$d · border off",
                outer,
                inner
            )
        case .bars:
            let spaceShown = settings.spaceBarStyle.visibility.showsUnprompted
            let edge = edgeName(
                spaceShown
                    ? settings.spaceBarStyle.edge : settings.appBarStyle.edge
            )
            if settings.bothBarsCanShow, settings.sharedBarEdge == nil {
                return L(
                    "page_summary.bars.split_subtitle",
                    "Space Bar: %1$@ · App Bar: %2$@",
                    edgeName(settings.spaceBarStyle.edge),
                    edgeName(settings.appBarStyle.edge)
                )
            }
            if spaceShown {
                return L(
                    "page_summary.bars.shelf_subtitle",
                    "KiwiShelf · %1$@",
                    edge
                )
            }
            return L(
                "page_summary.bars.shelf_subtitle_space_hidden",
                "KiwiShelf · %1$@ · Space Bar hidden",
                edge
            )
        case .looks:
            if settings.animations.anyEnabled {
                return L(
                    "page_summary.colors.subtitle",
                    "Animations on · %1$d ms",
                    model.appWide.animationDurationMS
                )
            }
            return L(
                "page_summary.colors.subtitle_window_off",
                "Window animations off"
            )
        case .layoutDefaults:
            return Self.layoutSubtitle(settings)
        case .screens:
            return Self.screensSubtitle(
                displayCount: model.displays.count,
                pinCount: model.config.spacePins.count
            )
        // Names the page's two parts (#3184); its conflicts are
        // the shout's.
        case .shortcuts:
            return ShortcutsSegment.allCases.map(\.title)
                .joined(separator: " · ")
        case .mouseTrackpad:
            return mouseTrackpadSubtitle(model)
        case .kiwiHub:
            return kiwiHubSubtitle(model)
        case .profiles:
            let summaries = model.profiles.summaries
            guard !summaries.isEmpty else {
                return L(
                    "page_summary.profiles.none",
                    "No profiles yet — start here"
                )
            }
            // The connected count's default on this Mac (#3648).
            if let fallback = model.countDefault {
                return L(
                    "page_summary.profiles.subtitle",
                    "%1$d saved · %2$@ is default",
                    summaries.count,
                    fallback
                )
            }
            return L(
                "page_summary.profiles.subtitle_no_default",
                "%1$d saved",
                summaries.count
            )
        case .appRules:
            let rules = model.appRuleCount
            guard rules > 0 else {
                return L(
                    "page_summary.app_rules.none",
                    "No rules — every app tiles"
                )
            }
            return L(
                "page_summary.app_rules.subtitle",
                "%1$d apps pinned or floating",
                rules
            )
        case .kiwiVision:
            return kiwiVisionSubtitle(model)
        case .ai:
            // Fixed: KiwiDesk cannot know what an AI app has
            // configured, and a status line is ruled out (#1685).
            return L(
                "page_summary.ai.subtitle",
                "Set up and control KiwiDesk with your own AI app"
            )
        case .general:
            if model.autoStart.status.level != .off {
                return L(
                    "page_summary.general.subtitle",
                    "%1$@ · starts at login",
                    languageName
                )
            }
            return languageName
        case .macChecklist:
            return MacChecklistText.essentialsProgress(
                done: model.macChecklistDone,
                total: model.macChecklistTotal
            )
        }
    }

    /// Formats actionable shortcut conflict count badge
    /// (`KeybindingConflicts`, #1094/#1105).
    static func conflictShout(
        for destination: SettingsDestination,
        model: SettingsModel
    ) -> String? {
        guard destination == .shortcuts else { return nil }
        let count = model.actionableConflicts().count
        guard count > 0 else { return nil }
        guard count > 1 else {
            return L("page_summary.conflict_one", "1 conflict")
        }
        return L(
            "page_summary.conflict_many",
            "%1$d conflicts",
            count
        )
    }

    /// Distinct layout modes across declared spaces.
    private static func layoutsInUse(
        _ model: SettingsModel
    ) -> Int {
        Set(
            model.config.spaces.map {
                model.config.spaceModes[$0] ?? .bsp
            }
        ).count
    }

    private static func edgeName(_ edge: AppBarEdge) -> String {
        AppBarOptions.edge
            .first { $0.0 == edge }?.1 ?? ""
    }

    /// Native display name for currently effective locale
    /// (`LocaleNativeName`).
    private static var languageName: String {
        LocaleNativeName.name(
            for: LocalizationManager.shared.effectiveLocale
                ?? "en"
        )
    }
}

extension AnimationSettings {
    /// The window toggles "Animate windows" stands for: its reading
    /// and its write both take this one list.
    static var masterToggles: [WritableKeyPath<AnimationSettings, Bool>] {
        [\.onWindowResize, \.onWindowSwap, \.onRelayout, \.onStateChange]
    }

    /// True when any window animation is enabled.
    var anyEnabled: Bool {
        Self.masterToggles.contains { self[keyPath: $0] }
    }
}

extension PageSummary {
    /// The running state, so the card is worth reading (#2103):
    /// off with the chord that turns it on, or on with its values.
    @MainActor static func kiwiVisionSubtitle(
        _ model: SettingsModel
    ) -> String {
        guard model.core.kiwiVisionIsOn else {
            guard
                let chord = ShortcutsOpenBinding.comboGlyphs(
                    core: model.core,
                    lua: KeybindingCatalog.toggleKiwiVision.lua
                )
            else {
                return L(
                    "page_summary.kiwivision.off_no_shortcut",
                    "Off · no shortcut yet"
                )
            }
            return L(
                "page_summary.kiwivision.off",
                "Off · %1$@ turns it on",
                chord
            )
        }
        let dim = SettingsValueReadout.percent(
            model.appWide.visionDim / 100
        )
        // The blur as drawn: Reduce transparency stands it down.
        return model.core.kiwiVisionDrawsBlur
            ? L(
                "page_summary.kiwivision.on_blur",
                "On · Dim %1$@, blur on",
                dim
            )
            : L(
                "page_summary.kiwivision.on_no_blur",
                "On · Dim %1$@, blur off",
                dim
            )
    }
}

extension PageSummary {
    /// How many gestures each device binds on the selected layer.
    static func mouseTrackpadSubtitle(_ model: SettingsModel) -> String {
        func count(_ device: GestureInput.Device) -> Int {
            GestureListEdits.rows(
                in: model.gestureLayerMap,
                on: device,
                scope: model.gestureScope
            ).count
        }
        return L(
            "page_summary.mouse_trackpad.subtitle",
            "Mouse: %1$d · Trackpad: %2$d",
            count(.mouse),
            count(.trackpad)
        )
    }
}
