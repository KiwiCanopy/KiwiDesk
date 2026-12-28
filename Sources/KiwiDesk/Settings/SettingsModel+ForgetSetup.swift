import Foundation
import KiwiDeskCore

/// The Known screen setups card's forget (#3324): Core forgets
/// through its one verb, and the open draft follows what that
/// write wrote, so its next Save writes nothing back.
extension SettingsModel {
    /// Parks the forget of `setup` behind its confirm; a setup has
    /// no undo. The connected one never gets here — its ✕ is
    /// greyed, and Core refuses it anyway.
    func confirmingSetupForget(_ setup: KnownMonitorSet) {
        let label = knownSetupLabel(setup)
        pendingDiscard = PendingDiscard(
            kind: .forgetSetup(label: label),
            message: forgetMessage(setup),
            confirmLabel: L("profiles.known.forget.button", "Forget"),
            perform: { [weak self] in self?.forgetSetup(setup) }
        )
    }

    /// The confirm's body: what leaves with the setup, the dormant
    /// sentence where it was its profile's last, and no undo.
    func forgetMessage(_ setup: KnownMonitorSet) -> String {
        var parts = [Self.forgetLead(setup)]
        if setup.isProfilesLast {
            parts.append(
                L(
                    "profiles.known.forget.confirm.dormant",
                    "“%1$@” keeps its settings, but you'll have to "
                        + "load it by hand until it gets a screen "
                        + "setup again.",
                    setup.profile
                )
            )
        }
        parts.append(
            L("profiles.known.forget.confirm.no_undo", "You can't undo this.")
        )
        return parts.joined(separator: "\n\n")
    }

    /// What the forget takes beyond the setup (#3644 ▸ data-model
    /// ruling 7): the count's arrangement goes with its last setup,
    /// stays while another setup of the count remains, and stays
    /// dormant on a profile's only count.
    static func forgetLead(_ setup: KnownMonitorSet) -> String {
        let count = screensPhrase(setup.monitors.count)
        // A profile's only setup: the dormant sentence follows. Its
        // count's arrangement still goes where it knows another.
        if setup.isProfilesLast, setup.takesArrangement {
            return L(
                "profiles.known.forget.confirm.message.last_only",
                "This is the only setup in “%1$@”, so its Space "
                    + "arrangement and per-screen bar edges for %2$@ "
                    + "go too. Desktops bound to this setup lose that "
                    + "binding.",
                setup.profile,
                count
            )
        }
        if setup.isProfilesLast {
            return L(
                "profiles.known.forget.confirm.message.only",
                "This setup leaves “%1$@”. Desktops bound to this "
                    + "setup lose that binding.",
                setup.profile
            )
        }
        if setup.takesArrangement {
            return L(
                "profiles.known.forget.confirm.message.last",
                "This is the last setup with %2$@ in “%1$@”, so its "
                    + "Space arrangement and per-screen bar edges for "
                    + "%2$@ go too. Desktops bound to this setup lose "
                    + "that binding. “%1$@” keeps its setups for other "
                    + "screen counts.",
                setup.profile,
                count
            )
        }
        return L(
            "profiles.known.forget.confirm.message.shared",
            "This setup leaves “%1$@”. “%1$@” keeps its Space "
                + "arrangement and per-screen bar edges for %2$@ in "
                + "its other setups. Desktops bound to this setup "
                + "lose that binding.",
            setup.profile,
            count
        )
    }

    /// A setup's name as every other row on the page names it
    /// (`setupLabels`), so one setup never reads two ways.
    func knownSetupLabel(_ setup: KnownMonitorSet) -> String {
        setupLabels([setup.monitors])[0]
    }

    /// Forgets through Core's one forget, as the CLI's verb does,
    /// and narrates a refusal from its case (core-boundaries.md);
    /// the draft follows through `adoptForgottenSetup`, which the
    /// write calls.
    func forgetSetup(_ setup: KnownMonitorSet) {
        profileWarning = nil
        do {
            try core.withUserMotion {
                try core.forgetMonitorSet(setup.monitors)
            }
        } catch let refusal as MonitorSetForgetError {
            profileWarning = Self.forgetRefusal(refusal)
        } catch {
            profileWarning = L(
                "profiles.known.forget_failed",
                "Forgetting the screen setup failed: %1$@",
                NewerFormatText.detail(error)
            )
            core.onLog("screen setup forget failed: \(error)")
        }
        refreshProfiles()
    }

    static func forgetRefusal(_ refusal: MonitorSetForgetError) -> String {
        switch refusal {
        case .connected:
            return L(
                "profiles.known.connected.help",
                "Disconnect these screens to forget this setup."
            )
        case .unknown:
            return L(
                "profiles.known.forget_unknown",
                "No profile holds this screen setup any more."
            )
        }
    }

    /// Core forgot `monitors` from `name` (`CapturedWrite`): the
    /// draft and its baseline drop the setup's binding entries,
    /// and, where the draft edits that profile, the bar edges of
    /// screens its remaining setups no longer hold — or the next
    /// Save writes them back. Reached from the window controller,
    /// for a forget from any door.
    func adoptForgottenSetup(_ monitors: [String], from name: String) {
        refreshProfiles()
        config.profileBindings.forgetSetup(monitors)
        cleanConfig.profileBindings.forgetSetup(monitors)
        if (editingProfile ?? core.profiles.currentName) == name {
            // The refresh above rebuilt the holder's summary, so its
            // counts are the ones Core's forget read.
            let scope = core.screenEdgeScope(
                counts: draftScreenCounts,
                shares: config.settings.displayAreas,
                order: screenOrder,
                forgetting: monitors.count
            )
            config.settings.keepScreenEdges(in: scope)
            cleanConfig.settings.keepScreenEdges(in: scope)
            // A count whose arrangement went takes its splits and
            // lineups too (#3644 ▸ data-model ruling 7, #3821).
            // The live draft keeps the connected count's splits, as
            // Core keeps the live copy's; a stored draft follows
            // the file.
            if !draftScreenCounts.contains(monitors.count),
                editingProfile != nil
                    || monitors.count != profiles.connectedScreenCount
            {
                config.settings.dropAreas(count: monitors.count)
                cleanConfig.settings.dropAreas(count: monitors.count)
                config.lineups.forget(count: monitors.count)
                cleanConfig.lineups.forget(count: monitors.count)
            }
        }
        refreshBindingReadings()
        recomputeDirty()
    }
}
