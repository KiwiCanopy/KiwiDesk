import Foundation

/// A stored screen setup as the Known screen setups card and
/// `list_monitor_sets` read it (#3324): one exact combination of
/// screens and the profile holding it.
public struct KnownMonitorSet: Hashable, Sendable {
    /// Sorted `Name:WxH` fingerprints — the setup's identity.
    public let monitors: [String]
    public let profile: String
    public let isConnected: Bool
    /// The profile holds no other setup, so forgetting this one
    /// leaves it dormant (#1530).
    public let isProfilesLast: Bool
    /// Forgetting it also forgets its count's arrangement — the
    /// count's last setup in a profile knowing another count
    /// (`Profile.forgetArrangement(count:)`, #3644).
    public let takesArrangement: Bool

    public init(
        monitors: [String],
        profile: String,
        isConnected: Bool,
        isProfilesLast: Bool,
        takesArrangement: Bool
    ) {
        self.monitors = monitors
        self.profile = profile
        self.isConnected = isConnected
        self.isProfilesLast = isProfilesLast
        self.takesArrangement = takesArrangement
    }
}

extension KnownMonitorSet {
    /// The card's and `list_monitor_sets`' one order (#3374): the
    /// connected setup first, then by screen count, then by the
    /// screens' names collated in `locale` — the app's language,
    /// which the card's labels are drawn in — then by their sizes,
    /// so a same-named pair the card labels by size reads in size
    /// order; the profile settles what is left.
    public static func listOrder(
        in locale: Locale
    ) -> (KnownMonitorSet, KnownMonitorSet) -> Bool {
        { a, b in
            if a.isConnected != b.isConnected { return a.isConnected }
            if a.monitors.count != b.monitors.count {
                return a.monitors.count < b.monitors.count
            }
            for (x, y) in [(a.names, b.names), (a.sizes, b.sizes)] {
                switch x.compare(
                    y,
                    options: collation,
                    range: nil,
                    locale: locale
                ) {
                case .orderedAscending: return true
                case .orderedDescending: return false
                case .orderedSame: continue
                }
            }
            return (a.profile, a.monitors.joined(separator: "\n"))
                < (b.profile, b.monitors.joined(separator: "\n"))
        }
    }

    /// `localizedStandardCompare`'s options short of its forced
    /// order, so equal names fall through to the sizes.
    private static let collation: String.CompareOptions = [
        .caseInsensitive, .numeric, .widthInsensitive,
    ]

    /// The group a divider closes in the card: the connected setup
    /// alone, then one per screen count.
    public var listGroup: Int { isConnected ? 0 : monitors.count }

    /// The screens' names, the label's words without its list
    /// punctuation, which is the GUI's to localize.
    private var names: String {
        monitors.map { Display.fingerprintParts($0).name }
            .joined(separator: "\n")
    }

    /// The screens' sizes, in the same order.
    private var sizes: String {
        monitors.map { Display.fingerprintParts($0).size }
            .joined(separator: "\n")
    }
}

/// Why a forget wrote nothing — a case, never a GUI sentence
/// (core-boundaries.md). `description` is the CLI's English.
public enum MonitorSetForgetError: Error, Equatable,
    CustomStringConvertible
{
    /// The connected setup: the next Save would write it back.
    case connected
    /// No profile holds the setup.
    case unknown

    /// The `reason` code a command answers with.
    public var code: String {
        switch self {
        case .connected: return "connected_setup"
        case .unknown: return "unknown_setup"
        }
    }

    public var description: String {
        switch self {
        case .connected:
            return
                "The connected screen setup can't be forgotten; "
                + "disconnect those screens first."
        case .unknown:
            return
                "No profile holds that screen setup "
                + "(see list_monitor_sets)."
        }
    }
}

/// Forgetting a remembered screen setup (#3324): a page-level act
/// beside the claim-only chips, whose ruling amends #1530 in
/// `docs/design-decisions.md`.
extension KiwiCore {
    /// The app's language, which the card's labels are drawn in;
    /// English where the app shows inline English.
    static var listLocale: Locale {
        Locale(
            identifier: LocalizationManager.shared.effectiveLocale ?? "en"
        )
    }

    /// Every stored setup with its holder, in `listOrder`.
    public func knownMonitorSets() -> [KnownMonitorSet] {
        profiles.allProfiles()
            .flatMap { profile in
                profile.monitorSets.map { set in
                    KnownMonitorSet(
                        monitors: set.sortedKey,
                        profile: profile.name,
                        isConnected: isConnectedMonitorSet(set.monitors),
                        isProfilesLast: profile.monitorSets.count == 1,
                        takesArrangement: Self.forgetTakesArrangement(
                            set.sortedKey,
                            from: profile
                        )
                    )
                }
            }
            .sorted(by: KnownMonitorSet.listOrder(in: Self.listLocale))
    }

    /// Whether forgetting `monitors` from `profile` drops its
    /// count's arrangement: `forgetting` run on a copy, so the
    /// confirm and the write read one rule.
    static func forgetTakesArrangement(
        _ monitors: [String],
        from profile: Profile
    ) -> Bool {
        var copy = profile
        return forgetting(monitors, from: &copy) == .tookArrangement
    }

    /// What a forget did to one holder (`forgetting`).
    enum HolderForget: Equatable {
        case notHeld, setOnly, tookArrangement
    }

    /// A forget's step on one holder: the strip, then the count's
    /// arrangement where it was the count's last setup (#3644 ▸
    /// data-model ruling 7). The write and the confirm both take it.
    static func forgetting(
        _ monitors: [String],
        from holder: inout Profile
    ) -> HolderForget {
        guard ProfileManager.strip(monitors, from: &holder) else {
            return .notHeld
        }
        return holder.forgetArrangement(count: monitors.count)
            ? .tookArrangement : .setOnly
    }

    /// Forgets the stored setup `monitors` through the one strip a
    /// claim takes (`ProfileManager.strip`): nobody takes it, and a
    /// default left dormant keeps no flag. Where it was its holder's
    /// last setup of that count, the count's arrangement goes too
    /// (`Profile.forgetArrangement(count:)`), save a holder's only
    /// count, which stays dormant with its pins. The holder's
    /// per-screen bar edges outside its remaining setups and the
    /// connected screens go, and so does every stored Desktop
    /// binding entry scoped to the setup. Returns the holders,
    /// sorted — one, save a hand-edited duplicate
    /// `settleSharedSets` has not settled.
    @discardableResult
    public func forgetMonitorSet(_ monitors: [String]) throws -> [String] {
        let wanted = MonitorSet(monitors: monitors).sortedKey
        guard !isConnectedMonitorSet(wanted) else {
            throw MonitorSetForgetError.connected
        }
        var holders: [String] = []
        // A holder written before a failed write keeps the forget,
        // so what follows it runs for the holders that landed.
        defer { followForget(wanted, from: holders) }
        for var holder in profiles.allProfiles() {
            // The bars' keys follow through the scope below.
            guard Self.forgetting(wanted, from: &holder) != .notHeld
            else { continue }
            holder.settings.keepScreenEdges(
                in: screenEdgeScope(
                    counts: holder.screenCounts,
                    shares: holder.settings.displayAreas,
                    order: screenOrder(holding: holder.monitorSets),
                    forgetting: wanted.count
                )
            )
            try profiles.write(holder)
            holders.append(holder.name)
        }
        guard !holders.isEmpty else {
            throw MonitorSetForgetError.unknown
        }
        return holders.sorted()
    }

    /// The live copy of the holders' edges, the stored bindings
    /// and an open draft follow the files the forget wrote.
    private func followForget(_ setup: [String], from holders: [String]) {
        guard !holders.isEmpty else { return }
        if let current = profiles.currentName, holders.contains(current) {
            // Or the next Save writes the live copy's splits and
            // edges back. The connected count's stay (#3644).
            let count = setup.count
            if count != liveFingerprints.count,
                profiles.active?.screenCounts.contains(count) == false
            {
                tiler.settings.dropAreas(count: count)
                lineups.rewrite { $0.forget(count: count) }
            }
            tiler.settings.keepScreenEdges(in: liveScreenEdgeScope)
        }
        forgetSetupBindings(setup)
        for name in holders {
            profiles.onCapturedLive(name, .forgottenSetup(monitors: setup))
        }
    }

    /// The stored bindings' entries scoped to `setup` go, through
    /// the one sidecar rewrite; `init.lua`'s own lines stay its
    /// own, as a rename leaves them (`renameProfile`).
    private func forgetSetupBindings(_ setup: [String]) {
        do {
            try rewriteSidecarBindings { $0.forgetSetup(setup) }
        } catch SidecarError.missing {
            // A hand-written config: nothing stored to follow.
        } catch {
            onLog("forget setup: binding follow failed: \(error)")
        }
    }

    /// `list_monitor_sets` and `forget_monitor_set`. English — a
    /// machine contract (core-boundaries.md).
    func monitorSetCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        guard command == "forget_monitor_set" else {
            let counts = screenCountsByProfile()
            return .ok(
                .array(knownMonitorSets().map { Self.row($0, counts) })
            )
        }
        let screens = args.compactMap(\.stringValue)
        guard !screens.isEmpty, screens.count == args.count,
            !screens.contains("")
        else {
            return .fail(
                "expected screen fingerprints (see list_monitor_sets)"
            )
        }
        do {
            let holders = try forgetMonitorSet(screens)
            return .ok(
                .object([
                    "forgotten_from": .array(holders.map { .string($0) })
                ])
            )
        } catch let refusal as MonitorSetForgetError {
            return Self.refused(refusal)
        } catch {
            return .fail("\(error)")
        }
    }

    static func refused(_ refusal: MonitorSetForgetError) -> CommandResponse {
        CommandResponse(
            status: "error",
            data: .object(["reason": .string(refusal.code)]),
            error: refusal.description
        )
    }

    /// A setup's row; `screen_counts` names the counts its profile
    /// knows (#3644).
    private static func row(
        _ set: KnownMonitorSet,
        _ counts: [String: JSONValue]
    ) -> JSONValue {
        .object([
            "screens": .array(set.monitors.map { .string($0) }),
            "profile": .string(set.profile),
            "screen_counts": counts[set.profile] ?? .array([]),
            "connected": .bool(set.isConnected),
            "last_of_profile": .bool(set.isProfilesLast),
        ])
    }
}
