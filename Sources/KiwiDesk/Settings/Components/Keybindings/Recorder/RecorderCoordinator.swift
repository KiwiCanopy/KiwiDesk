import Combine
import Foundation
import KiwiDeskCore
import SwiftUI

/// Single-active-recorder coordinator managing keyboard capture and hotkey
/// suspension (#33, #34, #213).
@MainActor
final class RecorderCoordinator: ObservableObject {
    /// Active recording field ID.
    @Published private(set) var active: UUID?
    /// Invalidation generation counter for pending rejections.
    @Published private(set) var generation = 0
    /// Target shortcut row ID to scroll to upon rejection navigation.
    @Published var scrollTarget: String?
    /// Whether the page consumes `scrollTarget`; only the Shortcuts
    /// section does, so a Go to elsewhere would do nothing.
    let scrollsInPlace: Bool
    /// Where a collision is fixed when its page is elsewhere: Simple
    /// draws the row but not what it collides with, so its conflict
    /// popover offers the way there, handed the anchor of the card
    /// the row sits in (`\.recorderConflictAnchor`, #2737 ruling 7).
    /// A page that draws the colliding rows passes none.
    let fixElsewhere: ((String?) -> Void)?

    init(
        scrollsInPlace: Bool = false,
        fixElsewhere: ((String?) -> Void)? = nil
    ) {
        self.scrollsInPlace = scrollsInPlace
        self.fixElsewhere = fixElsewhere
    }

    /// Suspends/restores live hotkeys while any recorder is armed
    /// (#213): testing an existing shortcut mid-capture must not
    /// fire its action. Fires only on the nil↔armed edge, so
    /// switching between two fields never bounces the
    /// registration.
    var onArmedChange: (Bool) -> Void = { _ in }

    /// Hands the recorder the chords macOS answers first (#3136),
    /// nil once it lets go.
    var takeMacOSChords: ChordRecorder.TakeMacOSChords = { _ in }

    /// Points both hooks at the model the page edits.
    func holdHotkeys(of model: SettingsModel) {
        onArmedChange = { [weak model] in model?.setRecorderArmed($0) }
        takeMacOSChords = { [weak model] in
            model?.core.takeMacOSChordsForRecording($0)
        }
    }

    /// The Shortcuts page's part drawing a row, by the id a Go to
    /// scrolls to; nil off that page (#3184). The page sets it to
    /// `SettingsModel.shortcutsSegment(holding:)`, the answer a
    /// landing takes, so a conflict's link and its landing agree.
    var segmentHolding: ((String) -> ShortcutsSegment?)?

    /// Teardown closure for active event monitor.
    private var stopActive: (() -> Void)?

    /// Claims active recorder status, tearing down any existing monitor.
    func claim(_ id: UUID, teardown: @escaping () -> Void) {
        stopActive?()
        setActive(id)
        stopActive = teardown
    }

    func release(_ id: UUID) {
        guard active == id else { return }
        setActive(nil)
        stopActive = nil
    }

    /// Stops recording and invalidates pending rejection closures.
    func invalidate() {
        stopActive?()
        stopActive = nil
        setActive(nil)
        generation += 1
    }

    private func setActive(_ id: UUID?) {
        let wasArmed = active != nil
        active = id
        let armed = id != nil
        if armed != wasArmed { onArmedChange(armed) }
    }
}

/// Information describing a rejected shortcut recording collision (#34).
struct RecorderRejection {
    let combo: String
    let holder: String
    let holderRowID: String
    let replace: () -> Void
    /// The holder is another key of the same key sequence step
    /// (#1871), where the collision is scoped "in this step".
    var inStep = false
}

/// What an offer says, `replace` aside: a changed holder is a new
/// offer (#3258). A new field the line draws joins the comparison.
extension RecorderRejection: Equatable {
    static func == (a: Self, b: Self) -> Bool {
        a.combo == b.combo && a.holder == b.holder
            && a.holderRowID == b.holderRowID && a.inStep == b.inStep
    }
}

enum RecorderPreflight {
    /// Computes unique row identifier for scrolling.
    static func rowID(_ binding: KeyBinding) -> String {
        binding.kind == .navigation
            ? binding.lua : binding.id.uuidString
    }

    /// Evaluates conflicting shortcut bindings. A PURE query: it
    /// runs from chord previews and render passes, so it must
    /// never mutate the bindings (#181 review H2 — a preview
    /// keystroke deleted a row). `commit` must look its row up at
    /// write time, because Replace mutates the array first. `release`
    /// hears of the holder before it loses its key
    /// (`SettingsModel.releaseKey`), and the chord is committed as the
    /// holder spells it, which is how the files compare it (#4382).
    @MainActor static func rejection(
        combo: String,
        excluding isOwn: @escaping (KeyBinding) -> Bool,
        bindings: Binding<[KeyBinding]>,
        config: GuiConfig,
        release: @escaping (UUID) -> Void,
        commit: @escaping (String) -> Void
    ) -> RecorderRejection? {
        guard
            let holder = bindings.wrappedValue.first(where: {
                !$0.combo.isEmpty
                    && KeyCombo.equivalent($0.combo, combo)
                    && !isOwn($0)
            })
        else { return nil }
        let label = KeybindingCatalog.localizedName(
            of: holder,
            config: config
        )
        return RecorderRejection(
            combo: combo,
            holder: label,
            holderRowID: rowID(holder),
            replace: {
                release(holder.id)
                var rows = bindings.wrappedValue
                if let index = rows.firstIndex(where: {
                    $0.id == holder.id
                }) {
                    if holder.kind == .navigation {
                        rows.remove(at: index)
                    } else {
                        rows[index].combo = ""
                    }
                    bindings.wrappedValue = rows
                }
                commit(holder.combo)
            }
        )
    }
}

private struct RecorderConflictAnchorKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// The anchor of the card a recorder sits in, where its
    /// `RecorderCoordinator.fixElsewhere` lands (#2737).
    var recorderConflictAnchor: String? {
        get { self[RecorderConflictAnchorKey.self] }
        set { self[RecorderConflictAnchorKey.self] = newValue }
    }
}
