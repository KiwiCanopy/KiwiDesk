import KiwiDeskCore
import SwiftUI

/// One device's gesture list (#3199 ▸ Ruling): Natural scrolling
/// first, then a row per bound gesture, the seeds included as real
/// rows, then Add and Restore Defaults. Rows are sorted when the
/// card appears (gesture, then keys) and never re-sorted while
/// editing; a new row stays at the bottom until the page reopens.
struct GestureListCard: View {
    @ObservedObject var model: SettingsModel
    let device: GestureInput.Device
    /// The card's title and search anchor: the Natural scrolling
    /// row it leads with names the device.
    let control: SettingsControl
    let catalog: SequenceActionCatalog

    @State var entries: [GestureListEntry] = []
    @State private var open: Set<UUID> = []
    /// Rows with no action yet, which the map does not hold.
    @State private var pending: Set<UUID> = []
    /// The row whose recorder arms as it appears.
    @State private var fresh: UUID?
    @State private var seeded = false
    /// Who else changed this card's seeded gestures, read as
    /// Restore Defaults asks (#3248); empty draws no dialog.
    @State private var elsewhere: [String] = []

    private var offered: [GestureInput] {
        GestureListEdits.inputs(on: device)
    }

    var body: some View {
        SettingsSection(control, help: help) {
            GestureColumnsHost(fit: fit) {
                VStack(alignment: .leading, spacing: 10) {
                    naturalRow
                    Divider()
                    revealed(boundRows)
                    if device == .trackpad {
                        GestureRule()
                        GestureTrackpadFoot(model: model)
                    }
                }
            }
        }
        .onAppear(perform: snapshot)
        // Another profile's page is a fresh list, sorted (#3225).
        .onChange(of: model.target) { reload() }
        .onChange(of: model.reachPage) { reload() }
        // A layer pick reloads, as another profile's page does.
        .onChange(of: model.nav.shortcutsLayerSelection) { reload() }
        .onChange(of: model.gestureLayerMap) { _, base in
            entries = GestureListEdits.reconcile(
                entries,
                pending: pending,
                in: base,
                on: device,
                scope: model.gestureScope
            )
            // A row that took an action is the map's from here on.
            pending = pending.filter { id in
                entries.first { $0.id == id }.map {
                    GestureListEdits.action(
                        of: $0.key,
                        in: base,
                        scope: model.gestureScope
                    ) == nil
                } ?? false
            }
        }
    }

    /// The binding rows and their footer, one reveal target: the
    /// footer keeps it laid out while a card has no rows.
    private var boundRows: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach($entries) { $entry in
                GestureListRow(
                    model: model,
                    entry: $entry,
                    others: entries.filter { $0.id != entry.id }
                        .map(\.key),
                    offered: offered,
                    catalog: catalog,
                    open: $open,
                    armsOnAppear: fresh == entry.id,
                    onUnbound: { pending.insert(entry.id) },
                    onRemove: { remove(entry) }
                )
            }
            footer
        }
    }

    /// The bindings span both devices, so a hit washes both cards'
    /// rows and scrolls to the Mouse card's (#3301 ▸ ruling).
    @ViewBuilder private func revealed(
        _ rows: some View
    ) -> some View {
        switch device {
        case .mouse:
            rows.searchAnchored(
                SettingsCatalog.mouseTrackpad.gestureBindings
            )
        case .trackpad:
            rows.searchFlashEcho(
                SettingsCatalog.mouseTrackpad.gestureBindings
            )
        }
    }

    private var footer: some View {
        HStack {
            Button(action: add) {
                Label(GestureListWords.add, systemImage: "plus")
            }
            .settingsActionButton()
            Spacer()
            // Defaults are the default layer's alone (#3535 ▸ Ruling,
            // point 3.6): another layer starts empty.
            if model.gestureScope.isDefault {
                Button(GestureListWords.restoreDefaults, action: restore)
                    .settingsActionButton()
                    .disabled(
                        !GestureListEdits.differsFromDefaults(
                            on: device,
                            in: model.gestureLayerMap,
                            scope: model.gestureScope
                        )
                    )
                    .confirmationDialog(
                        GestureListWords.restoreAskTitle,
                        isPresented: asking,
                        titleVisibility: .visible
                    ) {
                        if let profile = model.reachProfile {
                            Button(RestoreReachWords.here(profile)) {
                                restore(.here)
                            }
                            .keyboardShortcut(.defaultAction)
                        }
                        Button(
                            RestoreReachWords.everyProfile,
                            role: .destructive
                        ) {
                            restore(.everyProfile)
                        }
                        Button(
                            L("spaces.delete_confirm.cancel", "Cancel"),
                            role: .cancel
                        ) {
                        }
                    } message: {
                        Text(GestureListWords.restoreAskMessage(elsewhere))
                    }
            }
        }
        .padding(.top, 4)
    }

    private var asking: Binding<Bool> {
        Binding(
            get: { !elsewhere.isEmpty },
            set: { if !$0 { elsewhere = [] } }
        )
    }
    // MARK: - Rows

    /// The rows as the map binds them; mixed rows open, the rest
    /// closed (#3199 ▸ Ruling).
    private func snapshot() {
        guard !seeded else { return }
        seeded = true
        reload()
    }

    private func reload() {
        entries = GestureListEdits.rows(
            in: model.gestureLayerMap,
            on: device,
            scope: model.gestureScope
        )
        .map { GestureListEntry($0) }
        open = Set(
            entries.filter {
                if case .split = GestureListEdits.action(
                    of: $0.key,
                    in: model.gestureLayerMap,
                    scope: model.gestureScope
                ) {
                    return true
                }
                return false
            }
            .map(\.id)
        )
        fresh = nil
        pending = []
    }

    /// A new row suggests the last gesture and arms its recorder.
    private func add() {
        let last = entries.last?.key.input
        let candidates = (last.map { [$0] } ?? []) + offered
        guard
            let key = candidates.map({ GestureKey($0) }).first(where: {
                key in !entries.contains { $0.key == key }
            })
        else { return }
        let entry = GestureListEntry(key)
        entries.append(entry)
        pending.insert(entry.id)
        fresh = entry.id
    }

    private func remove(_ entry: GestureListEntry) {
        if GestureListEdits.action(
            of: entry.key,
            in: model.gestureLayerMap,
            scope: model.gestureScope
        ) != nil {
            GestureListEdits.remove(
                entry.key,
                in: &model.gestureLayerMap,
                scope: model.gestureScope
            )
        }
        entries.removeAll { $0.id == entry.id }
        open.remove(entry.id)
        pending.remove(entry.id)
    }

    /// Asks only while another profile changed these gestures too;
    /// otherwise restores the edited profile at once (#3248).
    private func restore() {
        let others = model.gestureRestoreChangedElsewhere(on: device)
        if others.isEmpty {
            restore(.here)
        } else {
            elsewhere = others
        }
    }

    private func restore(_ reach: RestoreReach) {
        elsewhere = []
        model.restoreGestureDefaults(on: device, reach: reach)
        reload()
    }
}
