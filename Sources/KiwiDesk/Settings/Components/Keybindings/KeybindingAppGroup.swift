import AppKit
import KiwiDeskCore
import SwiftUI

/// Launch hotkeys group for applications (#334).
struct ApplicationsGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    /// Under the title, where no page around the card says what it
    /// is for (Simple, #2737).
    var caption: String?
    /// Whether a row draws which profiles its key reaches; Simple
    /// says nothing of profiles and draws no profiles menu, and a key
    /// made there reaches all of them, as one made in Advanced does
    /// by default (#2777 ruling 12).
    var drawsReach = true
    @Environment(\.systemShortcutState)
    var systemShortcutState
    @Environment(\.keybindingLayerName)
    var layerName
    /// The last pick that created nothing: WHICH app to ask
    /// about. Never the sentence, which `allBoundNotice` derives
    /// live (#1235).
    @State var refusal: InstalledApps.App?
    @Environment(\.shortcutsFilter) private var filter

    /// The pending announcement, cancelled by the next pick so a
    /// post cannot land after its sentence stopped being true —
    /// the shape `SettingsFooter` uses for the same reason.
    @State var refusalAnnouncement: DispatchWorkItem?
    /// Alphabetical display order snapshotted on section entry
    /// (#333). NOT recomputed on `bindings` mutation: the row's
    /// control is a `KeyRecorderField` capture, and a live re-sort
    /// could yank a row from under the cursor mid-record. A new
    /// row stays at the bottom this session.
    @State private var displayOrder: [UUID] = []
    /// A row's width and each row's right half, for `nameColumn`.
    @State var rowWidth: CGFloat?
    @State var trailingWidths: [UUID: CGFloat] = [:]

    var body: some View {
        SettingsSection(
            SettingsCatalog.shortcuts.openApplications,
            caption: caption,
            help: Self.actionHelp
        ) {
            if orderedAppIDs.isEmpty {
                // Worded FROM `shortcuts.app_behavior.help` (#678
                // Phase 4 pass 9): crossing SPACES is the
                // distinguishing behaviour, and the two verbs
                // differ in ten languages (l10n audit 2026-08-11).
                Text(
                    L(
                        "shortcuts.apps.empty",
                        "No app has a key of its own yet. Add one "
                            + "and its key takes you to that app's "
                            + "window, wherever it is, or launches "
                            + "the app if it isn't running."
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            let column = nameColumn
            ForEach(
                orderedAppIDs.filter { filter.shows($0.uuidString) },
                id: \.self
            ) { id in
                if let binding = bindingFor(id) {
                    row(binding, column: column)
                }
            }
            if filter.shows(ShortcutsFilterEntry.addApplication) {
                addRow
            }
        }
        .onAppear(perform: recomputeOrder)
        // The section view is reused across modes (no per-mode
        // `.id`), so `onAppear` fires once — re-snapshot on mode
        // change or later modes render in raw array order.
        // A layer switch is a different set of bindings, so the
        // caption would be unprompted rather than wrong — the
        // derivation keeps it true either way.
        .onChange(of: layerName) { _, _ in
            recomputeOrder()
            clearRefusal()
        }
    }

    /// Application binding IDs in snapshot alpha order with new rows
    /// appended (#333).
    private var orderedAppIDs: [UUID] {
        let appIDs =
            bindings
            .filter(Self.isAppRow)
            .map(\.id)
        let present = Set(appIDs)
        let known = displayOrder.filter(present.contains)
        let knownSet = Set(known)
        return known + appIDs.filter { !knownSet.contains($0) }
    }

    private func recomputeOrder() {
        displayOrder =
            bindings
            .filter(Self.isAppRow)
            .sorted { lhs, rhs in
                let order = lhs.label
                    .localizedCaseInsensitiveCompare(rhs.label)
                if order == .orderedSame {
                    return lhs.id.uuidString < rhs.id.uuidString
                }
                return order == .orderedAscending
            }
            .map(\.id)
    }

    private func bindingFor(_ id: UUID) -> Binding<KeyBinding>? {
        guard bindings.contains(where: { $0.id == id }) else {
            return nil
        }
        return Binding(
            get: {
                bindings.first { $0.id == id }
                    ?? KeyBinding(kind: .application)
            },
            set: { newValue in
                if let index = bindings.firstIndex(where: {
                    $0.id == id
                }) {
                    bindings[index] = newValue
                }
            }
        )
    }

    /// An app row; an Apple Shortcut row is its own card's (#3526).
    static func isAppRow(_ binding: KeyBinding) -> Bool {
        AppleShortcutAction.isAppRow(binding)
    }

    /// Removes the binding from the draft.
    func remove(_ id: UUID) {
        bindings.removeAll { $0.id == id }
    }
}
