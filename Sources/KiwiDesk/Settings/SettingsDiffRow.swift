import KiwiDeskCore

/// The two parts of the diff list (#2262).
enum SettingsDiffSection: Hashable {
    /// The draft's edits and the profile drift.
    case draft
    /// A stored setting changed live, outside Settings, and not
    /// saved: narrated saved → live.
    case live
}

/// How a diff row goes back to the draft's baseline (#792).
enum SettingsRowRevert: Hashable {
    /// Its census key's writer, at the row's instance
    /// (`SettingsRevertRegister`).
    case census
    /// The init.lua editor's text.
    case lua
    /// One profile's look switch (#1752).
    case look(profile: String)
    /// Every draft change a look paints, Simple's one row (#2745).
    case lookChanges
    /// One app's rule and the reach it was given (#1393).
    case ruleReach(app: String)
    /// The draft's renumber of the connected screens, put back whole
    /// (#3647).
    case screenNumbers
    /// A live change put back to its stored value through Core
    /// (#2411), by the row's keep ids.
    case live
    /// One binding, with the changed bindings now holding its
    /// saved chords (#2412, `BindingRevertSet`), and their reach.
    case binding(layer: String, lua: String)
    /// A layer created, deleted or renamed, put back whole with its
    /// bindings (#2412); it asks first.
    case layer(stored: String?, page: String?)
    /// One profile's membership of a layer, or the shared base's
    /// where `profile` is nil (#2412).
    case layerMembers(page: String, profile: String?)
    /// A lens created, deleted or renamed, put back whole with its
    /// chords (#2412); it asks first.
    case lens(stored: String?, page: String?)
    /// A lens's apps and settings, its name kept (#2412).
    case lensFields(page: String)
    /// Whether a lens reaches one saved profile (#2412).
    case lensReach(page: String, profile: String)
    /// A Space's rename, with the ones it trades names with (#4435).
    case spaceName(stored: SpaceID, page: SpaceID)
    /// Nothing a revert can undo: profile drift, a live change, a
    /// leaf no key claims, a reach this list only reports.
    case none
    /// The producer stated nothing: a key's own readout row takes
    /// its census writer, any other draws no ↺.
    case unstated
}

/// Display-ready row of the draft diff (`SettingsDiffRowsView`, #678 turn 9).
struct SettingsDiffRow: Identifiable, Hashable {
    /// Stable identity: census id plus instance discriminator.
    var id: String
    /// Census key the row belongs to.
    var key: SettingKey
    /// Localized label ("Outer gap", "Monocle · thickness").
    var label: String
    /// Display strings; nil when the change has no scalar to
    /// state — the row then renders its `changeNote` alone.
    var oldValue: String?
    var newValue: String?
    /// Localized change description for structural modifications.
    var changeNote: String?
    /// The jump lands on the area's root rather than the key's
    /// labelled control — for a row whose subject no control
    /// renders (#1197).
    var jumpsToAreaRoot = false
    /// Which part of the list the row is drawn in.
    var section: SettingsDiffSection = .draft
    /// A live row's unsaved leaves, as keep ids — what its Keep
    /// writes (#2368); empty on a draft row.
    var keepIDs: [String] = []
    /// The discriminator the row was minted with — a Space, an
    /// app, a rule entry — which its revert reads.
    var instance: String?
    /// How a ↺ on this row reverts it (#792). None until a producer
    /// says otherwise: `SettingsDiffRowSource` marks a key's own
    /// readout rows `.census`, so a new producer offers no ↺ by
    /// forgetting one.
    var revert: SettingsRowRevert = .unstated
    /// The rule this row changes, where another profile's reach row
    /// can name the same one: the fold joins on it, never on the
    /// label (#792).
    var subject: ReachSubject?
    /// A second rule the row changes with its subject, which the
    /// fold joins on too: the key a gesture move left (#3225).
    var pairedSubject: ReachSubject?
    /// The profiles a change also reached, drawn after the label. A
    /// reach row sets it where its change is the edited profile's
    /// own, and `SettingsDiffRowFold` moves it onto the rows of its
    /// `subject`.
    var reach: String?

    /// A plain value-pair row.
    static func change(
        _ key: SettingKey,
        instance: String? = nil,
        label: String,
        old: String?,
        new: String?,
        subject: ReachSubject? = nil
    ) -> SettingsDiffRow {
        SettingsDiffRow(
            id: rowID(key, instance: instance),
            key: key,
            label: label,
            oldValue: old,
            newValue: new,
            changeNote: nil,
            instance: instance,
            subject: subject
        )
    }

    /// A row whose change is structural rather than scalar.
    static func note(
        _ key: SettingKey,
        instance: String? = nil,
        label: String,
        note: String,
        areaRoot: Bool = false
    ) -> SettingsDiffRow {
        SettingsDiffRow(
            id: rowID(key, instance: instance),
            key: key,
            label: label,
            oldValue: nil,
            newValue: nil,
            changeNote: note,
            jumpsToAreaRoot: areaRoot,
            instance: instance
        )
    }

    private static func rowID(
        _ key: SettingKey,
        instance: String?
    ) -> String {
        guard let instance else { return key.id }
        return key.id + "#" + instance
    }
}
