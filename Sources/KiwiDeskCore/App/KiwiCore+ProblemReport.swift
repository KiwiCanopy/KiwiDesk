import AppKit

/// The live facts "Report a problem" and the log export carry
/// (#3214). Read-only; it judges nothing as saved or stored.
extension KiwiCore {
    public var problemReport: ProblemReport {
        ProblemReport(
            version: KiwiDeskVersion.semantic,
            macOS: Self.macOSVersion,
            screens: ScreenList.all.count,
            separateSpaces: tiler.applier.separateSpaces()
        )
    }

    /// `27.2.0`, from the numbers: the OS's own version string is
    /// localized, and a maintainer reads this.
    static var macOSVersion: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion)"
            + ".\(version.patchVersion)"
    }

    /// The keep document's roots the header diffs against what an
    /// install starts from; what differs prints as `ChangedSettings`
    /// admits it. Each other root is counted or left out below
    /// (`ProblemReportRootsTests` holds every root to one).
    /// The settings base is the starter's, not the bare type's, so
    /// an untouched setup lists only its screen-tuned leaves.
    static let headerDefaults: [String: JSONValue] = [
        KeepRoot.settings: StarterTuning.base().keepJSON ?? .null,
        KeepRoot.appWide: AppWideSettings().groupsJSON,
        KeepRoot.focusWrap: .string(FocusWrap.defaultMode.rawValue),
        KeepRoot.floatAutomatically: .bool(FloatGuess.enabledByDefault),
        KeepRoot.modeCycle: JSONValue(encoding: ModeCycle.defaultList)
            ?? .null,
        KeepRoot.spaceHistory: .string(
            SpaceHistoryKind.defaultKind.rawValue
        ),
        KeepRoot.scrollGesture: KeepPointer.setting(
            .number(ScrollGestureBase.defaults.stepLength),
            at: [KeepFamily.stepLength],
            in: KeepFamily.fields(of: .defaults)
        ),
    ]
    /// Listed whole under its own heading: a Space's layout has no
    /// default to differ from.
    static let headerListed = KeepRoot.spaceModes
    /// What names an app, a Space or a screen, or holds the user's own
    /// Lua: a log may land in public, so the header says how many there
    /// are and nothing else.
    static let headerCounted: [[String]] = [
        [KeepRoot.appRules], [KeepRoot.titledAppRules],
        [KeepRoot.floatRules], [KeepRoot.tileRules], [KeepRoot.gesture],
        KeepArrangement.lineups, KeepArrangement.pins,
    ]
    /// The shared values are in effect above, or hidden by the
    /// profile's own; one that is neither joins them
    /// (`withSharedAlone`). The screen order is always there, and the facts
    /// give its length.
    static let headerLeftOut: [[String]] = [
        [KeepRoot.shared], KeepArrangement.screenOrder,
    ]

    private var spaceLabels: SpaceLabels {
        SpaceLabels(state.workspaces.allSpaces.map(\.id))
    }

    /// Each Space's layout, `id = layout`, by id.
    var spaceLayoutLines: [String] {
        let labels = spaceLabels
        return state.workspaces.allSpaces.compactMap { space in
            labels[space.id.raw].map { "\($0) = \(space.mode.rawValue)" }
        }
        .sorted()
    }

    /// Every live value that differs from its built-in default, then
    /// how many rules, gestures, lineups and Screen pins there are.
    var changedSettingsLines: [String] {
        let live = Self.withSharedAlone(keepDocument)
        let writer = ChangedSettings(spaces: spaceLabels)
        return Self.headerDefaults.keys.sorted().flatMap { root in
            writer.lines(
                root: root,
                base: Self.headerDefaults[root],
                live: KeepPointer.value(at: [root], in: live),
                schema: Self.headerSchemas[root]
            )
        } + fallbackSpaceLine(live) + Self.countLines(live)
    }

    /// `document` with each shared value that has no value in effect
    /// beside it at that one's place: no profile can hold its own, so
    /// it is the one in effect (#4561).
    static func withSharedAlone(_ document: JSONValue) -> JSONValue {
        let shared = JSONValue.object([
            KeepRoot.shared: KeepPointer.value(
                at: [KeepRoot.shared],
                in: document
            ) ?? .object([:])
        ])
        let alone = KeepFamily.inEffect(
            KeepFamily.diff(.object([:]), shared),
            in: [document]
        )
        return alone.reduce(document) { out, path in
            let place = Array(path.dropFirst())
            // A rule or gesture without one is switched off, and the
            // counts below say how many are in effect.
            guard let root = place.first, headerDefaults[root] != nil
            else { return out }
            return KeepPointer.setting(
                KeepPointer.value(at: path, in: document),
                at: place,
                in: out
            )
        }
    }

    private func fallbackSpaceLine(_ live: JSONValue) -> [String] {
        let path = KeepArrangement.fallbackSpace
        guard
            let space = KeepPointer.value(at: path, in: live)?.stringValue
        else { return [] }
        let label = spaceLabels[space] ?? "text, not shown"
        return ["\(KeepPointer.string(path)) = \(label)"]
    }

    private static func countLines(_ live: JSONValue) -> [String] {
        let leaves = KeepFamily.diff(.object([:]), live)
        return headerCounted.compactMap { path in
            let count = leaves.count { $0.starts(with: path) }
            guard count > 0 else { return nil }
            return KeepPointer.string(path) + " = "
                + ChangedSettings.entries(count)
        }
    }

    /// The header an exported log opens with.
    public var logExportHeader: String {
        problemReport.logHeader(
            spaceLayouts: spaceLayoutLines,
            changedSettings: changedSettingsLines
        )
    }
}
