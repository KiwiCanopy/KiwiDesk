import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The UI-bridge verb family is three hand-mirrored lists — a
/// `UIBridgeHooks` field, a dispatched record, and the
/// `AppDelegate` wiring — plus the raise in the verb's arm, and a
/// verb missing any one of them fails in a way nothing else sees:
/// it answers and does nothing, or the CLI cannot send it. Both are
/// silent, and a per-verb unit test cannot catch either, because
/// such a test assigns the hook itself.
///
/// So the roster is DERIVED from the struct's own fields
/// (`parity-tests.md`: prefer reflection over a hand-listed
/// mirror) and the other three lists are held against it. The
/// field-name convention is the join: `onOpenSettings` names
/// `open_settings` and `onKiwihubShow` names the namespaced
/// `kiwihub.show`, stated on `UIBridgeHooks` itself.
///
/// Stated limit, the one reflection cannot close: `Mirror`
/// reports a closure field's label but not a callable value, so
/// this cannot fire a verb and observe the hook — it proves each
/// list NAMES the verb, not that the wiring closure does the
/// right thing. A verb's own suite owns that half, as
/// `OpenSettingsVerbTests` does.
@Suite("UI-bridge verb parity", .tags(.census))
@MainActor
struct UIBridgeParityTests {
    /// `onOpenSettings` -> `open_settings`; a leading namespace
    /// becomes its table: `onKiwihubShow` -> `kiwihub.show`. A flat
    /// verb wins over a table it starts like (`quit_kiwidesk`, `quit.*`).
    private func verbName(forField label: String) -> String {
        let flat = flatName(forField: label)
        if APIReference.dispatchable.contains(flat) { return flat }
        for table in APIReference.namespaces.keys
        where flat.hasPrefix(table + "_") {
            return table + "." + flat.dropFirst(table.count + 1)
        }
        return flat
    }

    private func flatName(forField label: String) -> String {
        let stem =
            label.hasPrefix("on")
            ? String(label.dropFirst(2)) : label
        var verb = ""
        for character in stem {
            if character.isUppercase, !verb.isEmpty {
                verb.append("_")
            }
            verb.append(Character(character.lowercased()))
        }
        return verb
    }

    private var verbs: [String] {
        Mirror(reflecting: UIBridgeHooks())
            .children
            .compactMap(\.label)
            .map(verbName(forField:))
    }

    @Test("Every hook field names a dispatched verb")
    func hooksAreDispatched() {
        let verbs = verbs
        // The roster is reflected, so it is empty if the struct
        // ever stops reporting fields — which would pass every
        // assertion below by having nothing to check.
        #expect(verbs.count >= 2)
        for verb in verbs {
            // Every verb answers through the dispatcher, so the
            // CLI and the IPC socket reach it (#2265, #4184); a
            // Lua-only one would be a GUI action they cannot send.
            #expect(
                APIReference.dispatchable.contains(verb),
                Comment(rawValue: verb)
            )
            #expect(
                !APIReference.luaOnly.contains(verb),
                Comment(rawValue: verb)
            )
        }
    }

    /// Every verb registers through the dispatcher, so only a call
    /// of its hook in Core says its arm raises it (#2265).
    @Test("Every hook field is raised somewhere in Core")
    func hooksAreRaised() throws {
        #expect(verbs.count >= 2)
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        var core = ""
        for file in try SourceScan.censusSources(under: root) {
            core += SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
        }
        for field in Mirror(reflecting: UIBridgeHooks())
            .children.compactMap(\.label)
        {
            #expect(
                core.contains("uiBridge.\(field)("),
                Comment(rawValue: field)
            )
        }
    }

    @Test("Every hook field is wired by the app delegate")
    func hooksAreWired() throws {
        #expect(verbs.count >= 2)
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var wired = ""
        for file in try SourceScan.censusSources(under: root) {
            wired += SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
        }
        for field in Mirror(reflecting: UIBridgeHooks())
            .children.compactMap(\.label)
        {
            // Keyed on the ASSIGNMENT, not the mention: a hook
            // named in a comment or read back somewhere is not
            // a hook the app answers.
            #expect(
                wired.contains("uiBridge.\(field) ="),
                Comment(rawValue: field)
            )
        }
    }
}
