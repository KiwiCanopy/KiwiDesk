import KiwiDeskCore
import SwiftUI

/// The "Applies to" popover (#1393): All profiles, then one box
/// per profile. The edited profile is always ticked; under All
/// profiles its followers are ticked and greyed, and a profile
/// with its own value stays tickable, which drops that value.
struct RuleReachChecklist: View {
    @ObservedObject var model: SettingsModel
    let family: RuleFamily
    let app: String
    /// What the row is about, in words: an app's name, or a
    /// shortcut's action.
    let subject: String
    let value: String
    /// Which row of a shortcut's action (`SettingsModel.keyReach`).
    var keyValue: String?

    var body: some View {
        if let reading {
            content(reading)
                .padding(12)
                .frame(minWidth: 260, alignment: .leading)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(
                    L(
                        "app_rules.reach.popover",
                        "Where %1$@'s rule applies",
                        name
                    )
                )
        }
    }

    private var reading: RuleReachReading? {
        switch family {
        case .space: model.spaceReach(app)
        case .titledSpace: model.titledSpaceReach(app)
        case .float:
            model.floatReach(app, describe: SettingsModel.floatWords)
        case .key: model.keyReach(app, value: keyValue)
        case .scroll: model.scrollReach(app)
        case .gesture: model.gestureReach(app)
        case .history: model.historyReach()
        case .wrap: model.wrapReach()
        case .cycle: model.cycleReach()
        case .tile: model.tileReach(app)
        case .autoFloat: model.autoFloatReach()
        case .tilingStart: model.tilingStartReach()
        case .tilingOffHides: model.tilingOffHidesReach(app)
        }
    }

    private var name: String { subject }

    private var header: String {
        L("app_rules.reach.subject", "%1$@ · %2$@", name, value)
    }

    private func content(_ reading: RuleReachReading) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(header)
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink3)
                // A gesture row's ✦ is read by its key's name (#3407).
                .accessibilityLabel(SidedChordWords.label(header))
            allProfiles(reading)
            Divider()
            ForEach(reading.profiles, id: \.self) { profile in
                profileRow(profile, reading)
            }
            ForEach(reading.unreadable, id: \.self) { profile in
                unreadableRow(profile)
            }
            ForEach(RuleReachWords.notes(reading), id: \.self) { note in
                Text(note)
                    .font(.caption)
                    .foregroundStyle(SettingsTheme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func allProfiles(_ reading: RuleReachReading) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Toggle(
                RuleReachWords.allProfiles,
                isOn: Binding(
                    get: { reading.shared },
                    set: {
                        model.setAllProfiles(
                            family,
                            app,
                            $0,
                            keyValue: keyValue
                        )
                    }
                )
            )
            .toggleStyle(.checkbox)
            .disabled(!reading.allTickable)
            caption(RuleReachWords.allCaption(reading), warning: false)
        }
    }

    private func profileRow(
        _ profile: String,
        _ reading: RuleReachReading
    ) -> some View {
        let own = reading.own[profile]
        let leftOut = reading.leftOut.contains(profile)
        let locked = reading.isLocked(profile)
        let follows = reading.follows(profile)
        // A shortcut's box greys where its layer is not (#2022): a
        // tick there would make the layer of one row.
        let lacking = reading.lacking.contains(profile)
        // A key sequence on either side of a taken chord refuses the
        // tick (#3124 ▸ Ruling 1).
        let clashing = reading.clashing.contains(profile)
        return VStack(alignment: .leading, spacing: 1) {
            Toggle(
                isOn: Binding(
                    get: { reading.users.contains(profile) },
                    set: {
                        model.setProfile(
                            family,
                            app,
                            profile,
                            $0,
                            keyValue: keyValue
                        )
                    }
                )
            ) {
                HStack(spacing: 4) {
                    Text(profile)
                    if let mark = RuleReachWords.mark(profile, reading) {
                        Text(mark).foregroundStyle(SettingsTheme.ink3)
                    }
                }
            }
            .toggleStyle(.checkbox)
            .disabled(
                locked || follows || lacking || clashing || reading.extraKey
            )
            .help(hint(locked: locked, follows: follows))
            if lacking {
                caption(
                    LayerReachWords.lacking(
                        RuleReachTable<String>.keyParts(app).layer
                    ),
                    warning: true
                )
            } else if clashing, let taker = reading.takenBy[profile] {
                caption(
                    L(
                        "app_rules.reach.key_sequence_clash",
                        "⚠ Key is used for %1$@; remove it there first",
                        taker
                    ),
                    warning: true
                )
            } else if let own {
                caption(
                    reading.ownIsShared.contains(profile)
                        ? L(
                            "app_rules.reach.shared_value",
                            "⚠ Shared rule: %1$@",
                            own
                        )
                        : L("app_rules.reach.own", "⚠ Own rule: %1$@", own),
                    warning: true
                )
            } else if let taker = reading.takenBy[profile] {
                caption(
                    L(
                        "app_rules.reach.key_taken",
                        "⚠ Key is used for %1$@",
                        taker
                    ),
                    warning: true
                )
            } else if leftOut {
                caption(
                    L("app_rules.reach.left_out", "⚠ Left out of this rule"),
                    warning: true
                )
            }
        }
    }

    private func unreadableRow(_ profile: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Toggle(profile, isOn: .constant(false))
                .toggleStyle(.checkbox)
                .disabled(true)
            caption(
                L(
                    "app_rules.reach.unreadable",
                    "⚠ Can't be read — see %1$@.",
                    SettingsDestination.profiles.title
                ),
                warning: true
            )
        }
    }

    private func caption(_ text: String, warning: Bool) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(
                warning ? SettingsTheme.warningInk : SettingsTheme.ink3
            )
            .padding(.leading, 20)
    }

    private func hint(locked: Bool, follows: Bool) -> String {
        if locked {
            return L(
                "app_rules.reach.locked_help",
                "You're editing this profile. To remove the rule "
                    + "here, use the trash."
            )
        }
        return follows
            ? L(
                "app_rules.reach.follows_help",
                "Follows %1$@.",
                RuleReachWords.allProfiles
            )
            : ""
    }
}
