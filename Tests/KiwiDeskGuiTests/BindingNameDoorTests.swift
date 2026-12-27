import Foundation
import Testing

/// A `KeyBinding` is named for display through ONE door,
/// `KeybindingCatalog.localizedName(of:config:)` (#2111, #96): a
/// hand-written "label, else Lua" shows the stored English
/// identifier in every locale. The scan covers both trees, since
/// Core hands the GUI the binding rather than a name (#2116).
/// Accepted limit: a file that
/// reaches a binding only through an inferred type or a renamed
/// accessor names no scope word and is review's to catch.
@Suite("Binding name door (#2111)", .tags(.census))
struct BindingNameDoorTests {
    private let home = "KeybindingCatalog+DisplayName.swift"

    /// Both trees: Core hands the GUI bindings to name, never a
    /// name it chose (#2116).
    private static let roots = ["Sources/KiwiDesk", "Sources/KiwiDeskCore"]
        .map {
            SourceScan.repoRoot(from: #filePath).appendingPathComponent($0)
        }

    /// Every `.label` READ in a binding-handling file outside the
    /// home, by file, exact count and reason. Keyed on the subject
    /// rather than on how it is compared: any new read reds until
    /// it is routed through the door or classified here.
    private let allowed: [String: (count: Int, reason: String)] = [
        // A key sequence's names (#1871): a leader or a key that
        // opens more keys runs no catalog action, so its stored
        // name is its only name.
        "KeySequence.swift": (
            1,
            "the leader's stored name, the hint panel's title"
        ),
        "KiwiCore+SequenceLuaAPI.swift": (
            2,
            "define_sequence: a step's name, read from its Lua table"
                + " into the step's stored binding"
        ),
        "KiwiCore+ShortcutGroups.swift": (
            1,
            "shortcut.list: a sequence entry carries its stored name"
        ),
        "KeySequenceHint.swift": (
            2,
            "a key sequence node's own name (#1871): a leader or a"
                + " key that opens more keys runs no catalog action;"
                + " and SidedChordWords.label, an unnamed crumb's"
                + " spoken chord (#3381)"
        ),
        "ShortcutsFilterEntry.swift": (
            2,
            "SettingsCensusLabel.label: a setting row's own title; and"
                + " a sequence's stored name, which the filter matches"
                + " as its row draws it (#4152)"
        ),
        "SequencePathWords.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read"
        ),
        "SequenceNodeRow+Recorder.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read"
        ),
        "SequenceNodeRow.swift": (
            1,
            "a sequence's or a branch's own name, typed in its field"
                + " (#4152)"
        ),
        "KeyRowTable+Edits.swift": (
            3,
            "compares a page row's stored label with the shared row's,"
                + " to keep the shared words; none is shown (#4302)"
        ),
        "SequenceTree.swift": (
            1,
            "a catalogue pick stores its command's English label, as"
                + " a navigation row does (#1871)"
        ),
        "ShortcutsGates.swift": (
            1,
            "a census row's text label key, matched to a reveal "
                + "anchor — no binding's label is read (#3260)"
        ),
        "ShortcutsPagePart.swift": (
            1,
            "a census row's text label key, matched to a reveal "
                + "anchor — no binding's label is read (#3060)"
        ),
        "KeyRecorderField+Narrowing.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read (#3256)"
        ),
        "SimpleKiwiHubKeys.swift": (
            1,
            "SidedChordWords.label, a chord's spoken words — no "
                + "binding's label is read (#2737)"
        ),
        "ShortcutsOpenBinding.swift": (
            3,
            "SidedChordWords.label, the spoken chord of a Pocket key, "
                + "an app's Pocket key and a KiwiHub side — no "
                + "binding's label is read (#2612, #2941, #4166)"
        ),
        "KeybindingAppGroup+Row.swift": (
            2,
            "an application row's label IS the added app's name: "
                + "its recorder's spoken name, and the row's name "
                + "where the Lua names no bundle (#2708)"
        ),
        "KeybindingAppGroup.swift": (
            2,
            "application rows sort by their app-name label"
        ),
        "ShortcutsReference+Bands.swift": (
            3,
            "an application row's app-name label when no bundle id "
                + "names it, and the rows' sort by that name; a key "
                + "sequence's leader and branch names, its path's own "
                + "names (#1871)"
        ),
        "ShortcutsReference+PocketApps.swift": (
            2,
            "the Apps band's sort by each launch row's app name, "
                + "read off both sides of the comparison"
        ),
        "KeybindingCatalog+PocketApps.swift": (
            1,
            "a NavCommand's label written into the Pocket key row it "
                + "creates (#2612)"
        ),
        "KeybindingImportClassifier.swift": (
            5,
            "a NavCommand's or shape's label WRITTEN into a binding: "
                + "the stored identifier, never displayed"
        ),
        "KeybindingCatalog+Layers.swift": (
            1,
            "a NavCommand's label written into a binding on rename"
        ),
        "KeybindingCatalog+Lineups.swift": (
            1,
            "a lineup row's stored label, which Core writes (#3821)"
        ),
        "LineupLuaArg.swift": (
            1,
            "a lineup rename compares a binding's label with the one "
                + "the catalog wrote, and writes the new name's (#3821)"
        ),
        "KeybindingCatalog+Lenses.swift": (
            3,
            "a lens rename compares a binding's label with the label "
                + "the catalog wrote for the old name, and writes the "
                + "new name's in its place (#2103)"
        ),
        "KeybindingNavRow.swift": (
            1,
            "a NavCommand's label stored on the binding it creates"
        ),
        "ShortcutsReference+Gestures.swift": (
            2,
            "a gesture row's own label beside its badge, named by "
                + "GestureListWords, never a binding's (#1873), and "
                + "read again as the key that merges one command's "
                + "rows into one (#3570)"
        ),
        "OnboardingGestures.swift": (
            1,
            "SidedChordWords.label speaks a gesture's chord; no "
                + "binding label is read (#1873)"
        ),
        "JumpPanelController+Shortcuts.swift": (
            1,
            "a built ShortcutRow's display label"
        ),
        // Core (#2116): it stores and compares the label and never
        // names a binding for display.
        "KeyLayer.swift": (
            6,
            "the type's own coding keys, equality and sameAction"
        ),
    ]

    /// A file is in scope when it can hold a binding: it names the
    /// type, the row table, or a binding. Lookaheads, not
    /// `\b`: Swift's Unicode word boundary does not break inside
    /// `label.count`.
    private let scope =
        /KeyBinding|KeyRowTable|binding|\.kept(?!\w)|\.dropped(?!\w)/

    /// A `.label` member read — `x.label`, `$0.label`, `x?.label`,
    /// `t[k]?.label` — but not an assignment to one.
    private let labelRead = /\.label(?!\w)(?!\s*=[^=])/

    private func sources() throws -> [(name: String, text: String)] {
        let files = try Self.roots.flatMap { root in
            let tree = try SourceScan.censusSources(under: root)
            // Per root: either tree alone clears a joint floor, so
            // the other could read nothing unnoticed (#635).
            #expect(tree.count > 50, "\(root.lastPathComponent)")
            return tree
        }
        return try files.map {
            (
                $0.lastPathComponent,
                SourceScan.stripComments(
                    try String(contentsOf: $0, encoding: .utf8)
                )
            )
        }
    }

    /// Label reads per in-scope file, literals and comments blanked
    /// so a localization key spelling `.label` is no read.
    private func labelReads() throws -> [String: Int] {
        var result: [String: Int] = [:]
        let files = try Self.roots.flatMap {
            try SourceScan.censusSources(under: $0)
        }
        for file in files {
            let text = try SourceScan.blankedSource(at: file)
            guard text.firstMatch(of: scope) != nil else { continue }
            let reads = reads(in: text)
            // Keyed by basename across two trees: a same-named
            // file adds rather than hides the other's reads.
            if reads > 0 {
                result[file.lastPathComponent, default: 0] += reads
            }
        }
        return result
    }

    private func reads(in text: String) -> Int {
        text.matches(of: labelRead).count
    }

    @Test("the door is declared once, in its home")
    func doorHasOneHome() throws {
        let files = try sources()
        let doors = files.filter {
            $0.text.firstMatch(
                of: /static func localizedName\(\s*of binding: KeyBinding/
            ) != nil
        }
        #expect(doors.map(\.name) == [home])
        // The fallback the door owns is in the door's own body.
        let door = try #require(doors.first).text
        let start = try #require(
            door.range(of: "static func localizedName(")
        )
        let end = try #require(
            door.range(
                of: "static func namedCommands(",
                range: start.upperBound..<door.endIndex
            )
        )
        let body = door[start.upperBound..<end.lowerBound]
        #expect(body.contains("binding.label.isEmpty"))
        #expect(body.contains("?? binding.lua"))
    }

    @Test("the label needle reads the subject, however it is spelled")
    func labelNeedleFailsClosed() {
        let reads = [
            "t.map { KeybindingCatalog.localizedLabel(for: $0.label) }",
            "let n = row?.label ?? \"\"\nreturn n.isEmpty ? k.lua : n",
            "binding.label != \"\" ? binding.label : binding.lua",
            "templates[key]?.label.count == 0",
        ]
        for read in reads {
            #expect(self.reads(in: read) > 0, "unmatched: \(read)")
        }
        // A write is no read, and neither is a longer member.
        #expect(self.reads(in: "binding.label = command.lua") == 0)
        #expect(self.reads(in: "view.labelsHidden()") == 0)
        // Scope admits a file that only reaches the row table.
        #expect("in tables: KeyRowTable...".firstMatch(of: scope) != nil)
        #expect("entry.dropped.combo".firstMatch(of: scope) != nil)
    }

    @Test("every binding label read is routed or classified")
    func everyLabelReadIsClassified() throws {
        let found = try labelReads()
        // Non-vacuous: the classified files are really scanned.
        #expect(found.count >= allowed.count)
        for (name, count) in found where name != home {
            let message =
                "\(name) reads .label \(count)x: name the binding "
                + "through KeybindingCatalog.localizedName, or "
                + "classify the read with its reason"
            #expect(allowed[name]?.count == count, "\(message)")
        }
        for (name, entry) in allowed {
            #expect(found[name] == entry.count, "\(name): stale")
        }
    }

    @Test("every recorder preflight names its holder in the page's config")
    func preflightTakesTheModelConfig() throws {
        var calls = 0
        for (name, text) in try sources() {
            var rest = text.startIndex
            while let hit = text.range(
                of: "RecorderPreflight.rejection(",
                range: rest..<text.endIndex
            ) {
                calls += 1
                rest = hit.upperBound
                let commit = text.range(
                    of: "commit:",
                    range: rest..<text.endIndex
                )
                let args = text[rest..<(commit?.lowerBound ?? rest)]
                #expect(
                    args.contains("config: model.config"),
                    "\(name): pass the page's model.config"
                )
            }
        }
        #expect(calls >= 3)
    }

    @Test("the reach column hands RuleReachControl the localized subject")
    func reachColumnPassesSubject() throws {
        let text = try #require(
            try sources().first {
                $0.name == "KeyReachColumn.swift"
            }
        ).text
        let start = try #require(text.range(of: "var body: some View"))
        let rest = start.upperBound..<text.endIndex
        let end = try #require(
            text.range(of: "static func reading(", range: rest)
        )
        let body = text[start.upperBound..<end.lowerBound]
        #expect(body.contains("RuleReachControl("))
        #expect(body.contains("subject: subject,"))
        let subject = try #require(
            text.range(of: "static func subject(")
        )
        let trash = try #require(
            text.range(of: "struct KeyReachTrash")
        )
        let property = text[subject.upperBound..<trash.lowerBound]
        #expect(property.contains("KeybindingCatalog.localizedName("))
    }
}
