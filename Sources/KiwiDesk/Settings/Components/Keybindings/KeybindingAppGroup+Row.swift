import KiwiDeskCore
import SwiftUI

/// Application shortcut row component (`KeybindingAppGroup`, `KeyBinding`).
extension ApplicationsGroup {
    /// The app is fixed once added, as on an App Rules row
    /// (#2708): another app is a new row from the add picker.
    /// `column` is the card's `nameColumn`.
    func row(
        _ binding: Binding<KeyBinding>,
        column: CGFloat?
    ) -> some View {
        ShortcutKeyRow(spacing: AppRowFit.gap) {
            identity(binding.wrappedValue, column: column)
                .shortcutLineTitle()
                // Ahead of the spacer, which would halve its room.
                .layoutPriority(1)
            if column != nil { actionMenu(binding) }
            Spacer(minLength: 0)
            rightHalf(binding)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: {
                    trailingWidths[binding.wrappedValue.id] = $0
                }
        } under: {
            // Too narrow for one line: under the name (#4152).
            if column == nil {
                actionMenu(binding)
                    .padding(
                        .leading,
                        SettingsMetrics.appRuleIdentityInset
                            - SettingsMetrics.menuTextInset
                    )
            }
        }
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            rowWidth = $0
        }
        .id(binding.wrappedValue.id.uuidString)
    }

    /// Profiles, keys and trash, whose width the card counts.
    func rightHalf(
        _ binding: Binding<KeyBinding>
    ) -> some View {
        HStack(alignment: .shortcutLine, spacing: AppRowFit.gap) {
            if drawsReach {
                KeyReachColumn(
                    model: model,
                    layer: layerName,
                    binding: binding.wrappedValue
                )
            }
            KeyRecorderField(
                name: recorderName(binding.wrappedValue),
                combo: binding.wrappedValue.combo,
                reading: model.conflictReading(
                    for: binding.wrappedValue,
                    in: bindings,
                    system: systemShortcutState
                ),
                narrowing: model.sideNarrowing(
                    for: binding.wrappedValue,
                    in: bindings
                ),
                preflight: { combo in
                    RecorderPreflight.rejection(
                        combo: combo,
                        excluding: {
                            [id = binding.wrappedValue.id] in
                            $0.id == id
                        },
                        bindings: $bindings,
                        config: model.config,
                        release: model.releaseKey,
                        commit: {
                            record(
                                $0,
                                id: binding.wrappedValue.id
                            )
                        }
                    )
                },
                onRecord: { record($0, into: binding) },
                sharedFrom: { model.keyRemovalReach(binding.wrappedValue) },
                onClear: {
                    model.recordKeyClear(binding.wrappedValue.id, $0)
                    binding.wrappedValue.combo = ""
                }
            )
            KeyReachTrash(
                model: model,
                layer: layerName,
                binding: binding.wrappedValue
            ) { remove(binding.wrappedValue.id) }
        }
    }

    /// The App Rules icon and name; a binding whose Lua names
    /// no bundle keeps the icon slot, so its menu still lines up.
    private func identity(
        _ binding: KeyBinding,
        column: CGFloat?
    ) -> some View {
        AppRuleIdentity(
            app: KeybindingCatalog.appBundleID(from: binding.lua) ?? "",
            name: Self.appName(binding),
            wraps: column == nil,
            column: column
        )
    }

    /// The one name the row both draws and speaks: the stored
    /// label, else the bundle's.
    static func appName(_ binding: KeyBinding) -> String {
        if !binding.label.isEmpty { return binding.label }
        return KeybindingCatalog.appBundleID(from: binding.lua).map {
            KeybindingCatalog.displayName(forBundleID: $0)
        } ?? ""
    }

    /// The recorder is the row's one control naming what it binds,
    /// and an app may hold a row per action.
    private func recorderName(_ binding: KeyBinding) -> String {
        L(
            "shortcuts.apps.recorder_name",
            "%1$@, %2$@",
            Self.appName(binding),
            Self.actionLabel(Self.action(binding))
        )
    }

    private func record(
        _ combo: String,
        into binding: Binding<KeyBinding>
    ) {
        binding.wrappedValue.combo = combo
        let id = binding.wrappedValue.id
        if let index = bindings.firstIndex(
            where: { $0.id == id }
        ) {
            model.noteRecordedCombo(
                bindings[index],
                in: bindings
            )
        }
    }

    /// Records shortcut combo lookup by ID (`UUID`).
    private func record(
        _ combo: String,
        id: UUID
    ) {
        guard
            let index = bindings.firstIndex(where: {
                $0.id == id
            })
        else { return }
        bindings[index].combo = combo
        model.noteRecordedCombo(
            bindings[index],
            in: bindings
        )
    }
}
