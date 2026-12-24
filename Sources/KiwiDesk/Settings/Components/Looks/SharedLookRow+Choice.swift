import KiwiDeskCore
import SwiftUI

/// The row's one choice (#2820 ▸ Ruling 1): Shared or This profile
/// only, for this page's profile alone, written at once and greyed
/// while the draft has unsaved edits. Switching an own look to
/// Shared asks first (`LookShareSheet`).
extension SharedLookRow {
    var choice: some View {
        Self.strip(
            selection: Binding(
                get: { follows },
                set: { pick($0) }
            )
        )
    }

    /// Each segment at its own label's width: equal ones outgrow the
    /// column beside the label (`LookCardFitTests`).
    static func strip(selection: Binding<Bool>) -> some View {
        SegmentedPicker(
            spokenLabel: choiceTitle,
            reservesWeight: true,
            selection: selection,
            options: [(sharedTitle, true), (ownTitle, false)]
        )
        .fixedSize()
    }

    /// The control's own name, which `SharedLookPointer` links by.
    static var choiceTitle: String { SettingsCatalog.colors.sharedLook.text }

    private static var sharedTitle: String {
        L("looks.reach.shared", "Shared")
    }

    private static var ownTitle: String {
        L("looks.reach.own_only", "This profile only")
    }

    private var follows: Bool {
        guard let edited else { return false }
        return model.lookFollows[edited] == true
    }

    private func pick(_ shared: Bool) {
        guard let edited, shared != follows else { return }
        guard shared else {
            model.applyLookSwitch(edited, .own)
            return
        }
        // No shared look yet: this profile's look seeds it, so
        // nothing is lost and nothing asks.
        guard model.core.sharedLook != nil else {
            model.applyLookSwitch(edited, .use)
            return
        }
        shareRequest = request(for: edited)
    }

    private func request(for profile: String) -> LookShareRequest {
        let draft = model.config.settings
        let shared = model.core.sharedLook?.worn(over: draft) ?? draft
        let bundled = model.core.bundledLooks
        return LookShareRequest(
            profile: profile,
            own: draft,
            shared: shared,
            ownPattern: LookPattern(wornBy: draft, among: bundled),
            sharedPattern: LookPattern(wornBy: shared, among: bundled),
            spaceLabels: BarsPanelPreview.spaceLabels(of: model.config),
            users: model.sharedLookUsers(besides: profile),
            savedAs: model.userLooks.first {
                $0.match(draft, among: model.userLooks) == .applied
            }?.name
        )
    }

    func answer(
        _ request: LookShareRequest,
        _ choice: LookShareChoice,
        saveFirst: Bool
    ) {
        if saveFirst, !saveOwnLook(of: request.profile) {
            model.profileWarning = L(
                "looks.save_failed",
                "KiwiDesk can't write your saved looks — they may come "
                    + "from a newer KiwiDesk."
            )
            return
        }
        switch choice {
        case .useShared: model.applyLookSwitch(request.profile, .use)
        case .makeShared: model.applyLookSwitch(request.profile, .make)
        }
    }

    /// Keeps the own look in My looks under the profile's name,
    /// numbered past a taken one. A refused write stages no switch:
    /// the save was the user's condition for it.
    private func saveOwnLook(of profile: String) -> Bool {
        let name = model.core.freeLookName(base: profile)
        defer { model.refreshLooks() }
        do {
            _ = try model.core.saveLook(
                named: name,
                from: model.config.settings
            )
            return true
        } catch {
            model.core.onLog("own look not saved to My looks: \(error)")
            return false
        }
    }
}
