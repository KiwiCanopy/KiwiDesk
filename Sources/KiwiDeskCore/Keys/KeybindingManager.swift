import Foundation

/// Modal keybinding manager with named layers and hold-to-glide
/// support (#1056, #1082).
@MainActor
public final class KeybindingManager {
    public static let defaultLayer = "default"

    public var lua: LuaInterpreter?
    public var onLog: @MainActor (String) -> Void = CoreLog.write
    /// The one layer-change seam, `(from, to)`, fired only when
    /// the layer actually changed. Core wires it to the
    /// `layer_change` event (#1168); everything else — the menu
    /// bar's icon included — listens on the bus.
    var onLayerChange: @MainActor (String, String) -> Void = { _, _ in }
    /// The tap took ⌃↩ for the Desktop overview's follow (#3761).
    public var onKiwiHubFollow: @MainActor () -> Void = {}
    /// The tap took the app strip's back key from macOS (#3136).
    public var onKiwiHubBack: @MainActor (_ repeated: Bool) -> Void = { _ in }
    /// The Hyper key's hold began, ended, or the key itself was let
    /// go (#3964).
    public var onHyper: @MainActor (HyperPhase) -> Void = { _ in }
    var macOSChords = MacOSChordState()

    public private(set) var currentLayer = defaultLayer
    /// True while a hotkey's Lua callback runs (#184): failure
    /// cues key off this, so the same command from CLI/IPC stays
    /// silent. Deliberately synchronous-only — deferred work runs
    /// with the flag off and never cues. Save/restore (not
    /// set/clear) in `fire`, so a callback pumping a nested run
    /// loop cannot clear the outer fire's flag.
    public internal(set) var isFiring = false
    /// The chord or tap whose callback runs now; nil for a key
    /// sequence, a timer or the CLI, which hold no key (#3964).
    public internal(set) var firingCombo: KeyCombo?
    /// Combos rejected during the most recent activation.
    public internal(set) var activationFailures: Set<KeyCombo> = []
    private var layers: [String: [KeyCombo: Int32]] = [:]
    /// Each layer's key sequences (#1871), beside `layers`: the
    /// keyboard tap answers the current layer's, never Carbon.
    var sequences: [String: [KeySequence]] = [:]
    /// Where an open sequence stands, nil once it closes (#1871):
    /// the hint panel's one input.
    var onSequenceProgress: @MainActor (KeySequenceProgress?) -> Void =
        { _ in }
    /// A scroll key while a sequence is open (#3175).
    var onSequenceScroll: @MainActor (KeySequenceScroll) -> Void = { _ in }
    /// KiwiHub's second chords, which scroll the sequence panel (#3175).
    var sequenceScrollKeys = KiwiHubKeys() {
        didSet { scrollKeysChanged(from: oldValue) }
    }
    /// The unbound-key sound: the core wires the refusal sound
    /// (#1871 ▸ unbound step key, `KiwiCore+Bootstrap`), so a bare
    /// manager stays silent.
    var beep: @MainActor () -> Void = {}
    /// Wraps each fire, named for its key: one undo step (#3515).
    var fireScope: @MainActor (_ label: String, _ fire: () -> Void) -> Void =
        { $1() }
    /// Whether the hint panel was last told a sequence is open.
    var sequenceOpen = false
    /// The sequence epoch: bumped with every row set the tap is
    /// handed and every main close, so a decision made before
    /// either is dropped (#1871).
    var sequenceGeneration: UInt64 = 0
    /// True while an end key's Lua runs: its own switch closes no
    /// sequence, since the tap closed one at the fire.
    var firingEndKey = false
    private var layerIcons: [String: String] = [:]
    /// What a Lua binding says of itself — description, group and
    /// symbol (#2544) — by layer and chord.
    private var layerMeta: [String: [KeyCombo: KeyBindingMeta]] = [:]
    /// Live registrations by id — the ONE home for "what is
    /// registered right now" (#1056/#1082): the unregister loop
    /// and the glide's arm check both read it, and the arm check
    /// is an EXISTENCE question, never a re-derivation of which
    /// binding to act on. A second id list beside it would be two
    /// homes drifting in opposite failure modes.
    var activeBindings: [UInt32: LiveBinding] = [:]

    struct LiveBinding {
        var ref: Int32
        var combo: KeyCombo
    }

    /// Box holding assigned registration id for handler closure (#1056).
    final class RegistrationBox {
        var id: UInt32?
    }

    /// Hold-to-glide engine (#1056, #1082).
    let holdGlide = HoldGlide()
    /// The Hyper layer's trigger and held registrations (#1870).
    var hyper = HyperLayer()
    /// A Hyper press while the active layer has no Hyper row
    /// (#2480); the core cues why.
    var onBareHyper: @MainActor () -> Void = {}
    /// `hyperHasShortcuts` flipped (#2480): Settings re-reads it.
    var onHyperShortcutsChange: @MainActor () -> Void = {}
    /// Schedules the Hyper hold's watchdog; returns its cancel.
    var hyperSchedule:
        @MainActor (
            TimeInterval, @escaping @MainActor () -> Void
        ) -> () -> Void = { delay, work in
            let item = DispatchWorkItem {
                MainActor.assumeIsolated { work() }
            }
            DispatchQueue.main.asyncAfter(
                deadline: .now() + delay,
                execute: item
            )
            return { item.cancel() }
        }
    /// What the last remap did, for the Settings row (#96).
    public internal(set) var hyperStatus = HyperKeyStatus.off
    /// Whether the Hyper key is on: its remap is in place, so F18
    /// arrives when it is pressed (`KiwiCore.applyHyperKey`).
    public internal(set) var hyperEnabled = false {
        didSet {
            guard hyperEnabled != oldValue else { return }
            activate(currentLayer)
        }
    }
    /// Whether sided shortcuts keep their side (#2601): on, every
    /// row on a chord with a sided row is answered by the side tap.
    public internal(set) var modifierSides = false {
        didSet {
            guard modifierSides != oldValue else { return }
            tapRefusal = nil
            activate(currentLayer)
        }
    }
    /// macOS refused the tap; asked again only once the switch
    /// moves, or every `bind` of a load would spawn and refuse.
    var tapRefusal: KeyboardTapRefusal?
    /// A `com.apple.symbolichotkeys` read for #3173's pass-through.
    var readSymbolicHotkey: (Int) -> SymbolicHotkeyEntry? =
        SymbolicHotkeys.liveRead
    /// `systemChords()`'s snapshot, dropped at each arming.
    var answeredChords: [(combo: KeyCombo, shortcut: SystemShortcut)]?
    /// `sideTapStatus` changed: Settings re-reads it (#96).
    var onSideTapStatusChange: @MainActor () -> Void = {}
    /// The keyboard tap's rows by id, side chords and modifier
    /// taps alike, beside `activeBindings`, which stays Carbon's.
    var tapBindings: [UInt32: LiveBinding] = [:]
    /// The rows a re-arm is replacing, whose ids it keeps.
    var reusableTapIDs: [UInt32: LiveBinding] = [:]
    var keyboardTap: KeyboardTapHandle?
    var nextTapID: UInt32 = 0
    /// What the keyboard tap did last, for the Settings row (#96).
    public internal(set) var sideTapStatus = SideTapStatus.off {
        didSet {
            if sideTapStatus != oldValue { onSideTapStatusChange() }
        }
    }
    /// The key-press stamp (#3914), kept across tap rebuilds, and
    /// the tap's clock a fired binding notes on it (#3919).
    let keyPressStamp = KeyPressStamp()
    var pressClock: KeyboardTap.Clock = KeyboardTap.liveClock
    /// Builds the keyboard tap: live here, inert in `makeTestCore`.
    lazy var makeKeyboardTap: KeyboardTap.Make = { [keyPressStamp] in
        KeyboardTap.live(
            consumers: $0,
            fire: $1,
            report: $2,
            pressStamp: keyPressStamp
        )
    }
    /// Set by `suspend` and `resume` alone (#213).
    var suspended = false
    /// The taps the keyboard tap holds (#1229);
    /// `KiwiCore.ownKeyWindowDidChange` is its one writer.
    var modifierTapHold = ModifierTapHold.none {
        didSet { holdChanged(from: oldValue) }
    }
    /// The refs whose structured binding runs a KiwiHub side's own
    /// Lua, carried as `opensKiwiHubSide`; set by `replaceLayers`,
    /// pruned by `releaseBinding`. A `keys.bind` function is never
    /// marked: its action cannot be read.
    var kiwiHubSideRefs: Set<Int32> = []
    var kiwiHubDoors = KiwiHubDoors()
    let registrar: HotkeyRegistrar

    public init(registrar: HotkeyRegistrar = CarbonHotkeyCenter()) {
        self.registrar = registrar
        wireHoldGlideChannels(registrar: registrar)
    }

    /// Bindings for specified layer name.
    public func bindings(
        for layer: String
    ) -> [KeyCombo: Int32] {
        layers[layer] ?? [:]
    }

    /// The layers holding Carbon rows.
    var pressLayers: [String] { Array(layers.keys) }

    /// Binds combo to Lua ref in default layer, with what the binding
    /// says of itself.
    func bind(_ combo: KeyCombo, ref: Int32, meta: KeyBindingMeta = .none) {
        layerMeta[Self.defaultLayer, default: [:]][combo] =
            meta == .none ? nil : meta
        let old = layers[Self.defaultLayer, default: [:]]
            .updateValue(ref, forKey: combo)
        if let old, old != ref {
            releaseBinding(old)
        }
        if currentLayer == Self.defaultLayer {
            activate(Self.defaultLayer)
        }
    }

    /// Defines layer with given bindings and optional icon.
    func defineLayer(
        _ name: String,
        bindings: [KeyCombo: Int32],
        icon: String? = nil,
        meta: [KeyCombo: KeyBindingMeta] = [:]
    ) {
        if lua != nil, let old = layers[name] {
            for ref in old.values
            where bindings.values.contains(ref) == false {
                releaseBinding(ref)
            }
        }
        layers[name] = bindings
        layerMeta[name] = meta.isEmpty ? nil : meta
        if let icon, !icon.isEmpty {
            layerIcons[name] = icon
        } else {
            layerIcons[name] = nil
        }
        if currentLayer == name {
            activate(name)
        }
    }

    public func icon(for layer: String) -> String? {
        layerIcons[layer]
    }

    /// What the binding on `combo` in `layer` says of itself; `.none`
    /// where it says nothing (#2544).
    public func meta(for layer: String, combo: KeyCombo) -> KeyBindingMeta {
        layerMeta[layer]?[combo] ?? .none
    }

    /// The refusal's message, nil on a switch; the caller logs (#3830).
    @discardableResult
    public func switchLayer(_ name: String) -> String? {
        guard
            name == Self.defaultLayer || layers[name] != nil
                || sequences[name] != nil
        else { return "unknown layer: \(name)" }
        let previous = currentLayer
        currentLayer = name
        activate(name)
        announce(from: previous, to: name)
        return nil
    }

    /// The one gate on "did the layer change" — the switch sites
    /// call it unconditionally.
    private func announce(from: String, to: String) {
        if from != to { onLayerChange(from, to) }
    }

    /// Resets all layers and releases Lua references on config reload.
    func reset() {
        // The trigger outlives a reset while Hyper is on, or a
        // reload that binds no row leaves F18 beeping (#2480);
        // `deactivate` drops it where Hyper is off.
        deactivate()
        if let lua {
            for bindings in layers.values {
                for ref in bindings.values {
                    lua.release(ref: ref)
                }
            }
        }
        releaseSequences(sequences)
        layers = [:]
        kiwiHubSideRefs = []
        kiwiHubDoors.refs = [:]
        sequences = [:]
        layerIcons = [:]
        layerMeta = [:]
        let previous = currentLayer
        currentLayer = Self.defaultLayer
        announce(from: previous, to: Self.defaultLayer)
        noteHyperShortcuts()
    }

    /// Atomically replaces layers from structured config.
    func replaceLayers(
        _ replacements: [String: [KeyCombo: Int32]],
        sequences newSequences: [String: [KeySequence]] = [:],
        icons: [String: String],
        preferredLayer: String,
        kiwiHubSideRefs newSideRefs: Set<Int32>,
        kiwiHubDoors newDoors: [Int32: KiwiHubSide] = [:]
    ) {
        let oldLayers = layers
        let oldSequences = sequences
        let oldCurrent = currentLayer

        deactivate()
        layers = replacements
        kiwiHubSideRefs = newSideRefs
        kiwiHubDoors.refs = newDoors
        sequences = newSequences
        if layers[Self.defaultLayer] == nil {
            layers[Self.defaultLayer] = [:]
        }
        layerIcons = icons

        if preferredLayer == Self.defaultLayer
            || layers[preferredLayer] != nil
        {
            currentLayer = preferredLayer
        } else {
            currentLayer = Self.defaultLayer
        }

        if let lua {
            for bindings in oldLayers.values {
                for ref in bindings.values {
                    lua.release(ref: ref)
                }
            }
        }
        releaseSequences(oldSequences)
        activate(currentLayer)
        announce(from: oldCurrent, to: currentLayer)
    }

    func fire(ref: Int32, combo: KeyCombo) {
        guard let error = call(ref: ref, combo: combo) else { return }
        onLog("keybinding disabled: \(error)")
        for (layer, var bindings) in layers {
            if bindings[combo] == ref {
                bindings[combo] = nil
                layers[layer] = bindings
            }
        }
        releaseBinding(ref)
        activate(currentLayer)
    }
}
