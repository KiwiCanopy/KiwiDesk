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
    /// install starts from, and the ones it leaves out with the
    /// reason (`ProblemReportRootsTests` holds every root to one).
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
        KeepRoot.scrollGesture: KeepFamily.fields(of: .defaults),
    ]
    /// Listed whole under its own heading: a Space's layout has no
    /// default to differ from.
    static let headerListed = KeepRoot.spaceModes
    /// A rule list is one leaf, so a diff would print it whole, and a
    /// rule names an app, as a gesture's Lua may. The shared values are
    /// in effect above, or hidden by the profile's own. The
    /// arrangement names screens, and a log may land in public.
    static let headerLeftOut: Set<String> = [
        KeepRoot.appRules, KeepRoot.floatRules, KeepRoot.titledAppRules,
        KeepRoot.tileRules, KeepRoot.gesture, KeepRoot.shared,
        KeepRoot.arrangement,
    ]

    /// Each Space's layout, `id = layout`, by id.
    var spaceLayoutLines: [String] {
        state.workspaces.allSpaces
            .map { "\($0.id.raw) = \($0.mode.rawValue)" }
            .sorted()
    }

    /// Every live value that differs from its built-in default, but
    /// for the app-wide maps keyed by an app or a title (#4526), left
    /// out as the rule lists are.
    var changedSettingsLines: [String] {
        let live = AppWideSettings.openKeyed.reduce(keepDocument) {
            KeepPointer.setting(nil, at: [KeepRoot.appWide] + $1, in: $0)
        }
        return Self.headerDefaults.keys.sorted().flatMap { root in
            ChangedSettings.lines(
                root: root,
                base: Self.headerDefaults[root],
                live: KeepPointer.value(at: [root], in: live)
            )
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
