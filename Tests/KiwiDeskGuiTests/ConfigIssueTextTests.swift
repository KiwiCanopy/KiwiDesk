import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Every `ConfigIssue.Kind` must render to real localized text at
/// the GUI boundary (#96/#601).
///
/// This is the half a source scan cannot reach. The boundary
/// guard (`CoreLocalizationBoundaryTests`) proves Core is not
/// *calling* `L()`; nothing about that stops a new `Kind` case
/// from being added and rendered as a hardcoded English literal
/// here — which is exactly how four of these messages shipped
/// untranslatable in the first place. Switching over the enum
/// makes the compiler demand a case, and these assertions demand
/// that the case produce a catalog-visible string.
/// `.serialized` and locale-pinned for the reason
/// `SystemShortcutNamesTests` and `StandardLayoutDisplayTests`
/// already carry: `LocalizationManager` is a process-wide
/// singleton and other suites `select()` into it concurrently, so
/// an unpinned assertion here is really about whichever catalog
/// won the race — `tests.md`'s "pin the display, never inherit
/// it", applied to the locale.
@Suite("Config issue text", .serialized)
@MainActor
struct ConfigIssueTextTests {
    private func pinEnglish() {
        LocalizationManager.shared.select("en")
    }

    private func reset() {
        LocalizationManager.shared.select(nil)
    }

    /// `ConfigIssue.Kind`'s cases without their payloads.
    /// Associated values rule out `CaseIterable` on the enum, so
    /// `caseOf` switches over it with no `default`: a new `Kind`
    /// fails to compile here, and the set check below then demands
    /// it in `kinds`.
    private enum KindCase: CaseIterable {
        case profileBroken, luaVMUnavailable, luaError
        case guiConfigUnreadable, newerFormat, unknownCall
        case retiredCall, missingFontFamily, unknownShortcutSymbol
        case deadShortcut, luaOverridden, kiwiHubKeyTaken
    }

    private func caseOf(_ kind: ConfigIssue.Kind) -> KindCase {
        switch kind {
        case .profileBroken: .profileBroken
        case .luaVMUnavailable: .luaVMUnavailable
        case .luaError: .luaError
        case .guiConfigUnreadable: .guiConfigUnreadable
        case .newerFormat: .newerFormat
        case .unknownCall: .unknownCall
        case .retiredCall: .retiredCall
        case .missingFontFamily: .missingFontFamily
        case .unknownShortcutSymbol: .unknownShortcutSymbol
        case .deadShortcut: .deadShortcut
        case .luaOverridden: .luaOverridden
        case .kiwiHubKeyTaken: .kiwiHubKeyTaken
        }
    }

    /// Every case at least once, some once per payload shape the
    /// text branches on.
    ///
    /// `profileBroken` appears once per `ProfileBrokenCause`,
    /// which is also this suite's coverage of `ProfileBrokenText`:
    /// that renderer has no suite of its own because every one of
    /// its sentences reaches the user through this switch, and the
    /// distinctness assertion below is what pins that the three
    /// causes do not collapse to one string (#678 Phase 4 pass 9).
    /// The row's OTHER reader — App ▸ Profiles — calls the same
    /// function, so a collapse here is a collapse there.
    private var kinds: [ConfigIssue.Kind] {
        // DERIVED from `allCases`, not restated: a fourth cause
        // then reaches the distinctness assertion below instead
        // of being forced into `ProfileBrokenText`'s switch by
        // the compiler and skipping every test here (architect
        // review, 2026-08-11).
        ProfileBrokenCause.allCases.map { .profileBroken($0) } + [
            .luaVMUnavailable,
            .luaError("attempt to index a nil value"),
            .guiConfigUnreadable,
            .newerFormat(.guiConfig),
            .unknownCall(
                name: "KiwiDesk.focsu",
                suggestion: "focus"
            ),
            .unknownCall(name: "KiwiDesk.nope", suggestion: nil),
            .retiredCall(
                name: "space_bar.set_edge",
                replacement: "kiwishelf.set_edge"
            ),
            .retiredCall(
                name: "space_bar.set_item_size",
                replacement: nil
            ),
            .missingFontFamily(name: "JetBrains Mono"),
            .unknownShortcutSymbol(
                layer: KeyLayer.defaultName,
                chord: "cmd+alt+k",
                symbol: "not.a.symbol"
            ),
            .unknownShortcutSymbol(
                layer: "resize",
                chord: "cmd+alt+k",
                symbol: "not.a.symbol"
            ),
            .deadShortcut(
                layer: KeyLayer.defaultName,
                chord: "cmd+alt+j",
                reason: .luaError("syntax error near 'end'")
            ),
            .deadShortcut(
                layer: "resize",
                chord: "cmd+alt+j",
                reason: .luaError("syntax error near 'end'")
            ),
            .deadShortcut(
                layer: KeyLayer.defaultName,
                chord: "cmd+nosuchkey",
                reason: .invalidChord
            ),
            .deadShortcut(
                layer: "resize",
                chord: "cmd+nosuchkey",
                reason: .invalidChord
            ),
            .luaOverridden(setting: "kiwishelf.dim_factor"),
            .kiwiHubKeyTaken(chord: "command+q", key: "left"),
        ]
    }

    @Test("Every kind renders non-empty, distinct text")
    func everyKindRenders() {
        pinEnglish()
        defer { reset() }
        #expect(Set(kinds.map(caseOf)) == Set(KindCase.allCases))
        var seen: Set<String> = []
        for kind in kinds {
            let text = ConfigIssueText.message(for: kind)
            #expect(!text.isEmpty, "\(kind) rendered empty")
            // Distinctness matters: a copy-paste that reused one
            // key for two cases would show the wrong sentence and
            // trip the localization collapse guard downstream.
            #expect(
                seen.insert(text).inserted,
                "\(kind) duplicates another kind's text"
            )
            // A layer other than the default is named in its text.
            if case .unknownShortcutSymbol(let layer, _, _) = kind,
                layer != KeyLayer.defaultName
            {
                #expect(text.contains(layer))
            }
            if case .deadShortcut(let layer, _, let reason) = kind {
                if layer != KeyLayer.defaultName {
                    #expect(text.contains(layer))
                }
                if case .luaError(let message) = reason {
                    #expect(text.contains(message))
                }
            }
            // The setting is named by its key (#3615).
            if case .luaOverridden(let setting) = kind {
                #expect(text.contains(setting))
            }
            // The chord drawn and the key named (#3951).
            if case .kiwiHubKeyTaken(_, let key) = kind {
                #expect(text.contains("⌘Q") && text.contains(key))
            }
        }
    }

    @Test("The interpreter's own message survives verbatim")
    func luaErrorKeepsItsDetail() {
        pinEnglish()
        defer { reset() }
        // The payload is machine output the user will search for,
        // so only the frame around it is localized — the same
        // rule that keeps CLI/IPC errors English.
        let detail = "init.lua:3: attempt to call a nil value"
        let text = ConfigIssueText.message(
            for: .luaError(detail)
        )
        #expect(text.contains(detail))
    }

    @Test("A suggestion changes the sentence, not just the data")
    func suggestionSelectsItsOwnKey() {
        pinEnglish()
        defer { reset() }
        // Two keys, because a translator cannot append "did you
        // mean X?" to a sentence that did not leave room for it.
        let without = ConfigIssueText.message(
            for: .unknownCall(name: "a.b", suggestion: nil)
        )
        let with = ConfigIssueText.message(
            for: .unknownCall(name: "a.b", suggestion: "a.c")
        )
        #expect(without != with)
        #expect(with.contains("a.c"))
        #expect(!without.contains("a.c"))
    }

    /// A retired call's replacement is named in the sentence —
    /// the one thing the user needs to fix their init.lua.
    @Test("A replacement changes the retired sentence")
    func replacementSelectsItsOwnKey() {
        pinEnglish()
        defer { reset() }
        let without = ConfigIssueText.message(
            for: .retiredCall(name: "a.b", replacement: nil)
        )
        let with = ConfigIssueText.message(
            for: .retiredCall(name: "a.b", replacement: "a.c")
        )
        #expect(without != with)
        #expect(with.contains("a.c"))
    }
}
