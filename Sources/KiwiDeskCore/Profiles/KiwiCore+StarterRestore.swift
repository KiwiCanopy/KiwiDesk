import Foundation

/// A restore asked of a file that is not the Starter (#3754).
/// Structure for the GUI to narrate (#96); `description` is the
/// log's English.
public struct StarterRestoreRefusal: Error, CustomStringConvertible,
    Equatable
{
    public let name: String

    public init(name: String) { self.name = name }

    public var description: String {
        "only the Starter can be restored; \(name) is not it"
    }
}

/// Restoring the Starter in place (#3754): the first-launch
/// generator for the connected screens, written over the file the
/// Profiles page's Built-in row shows.
extension KiwiCore {
    /// Rebuilds the Starter file `name` from `StarterSetup` for the
    /// connected screens and loads it — an explicit load, so it
    /// claims the connected setup and records last used. The file
    /// keeps its name, its id (the write door keeps a same-name
    /// file's) and its stamp, so Desktop bindings, per-Mac defaults
    /// and last used keep naming it; every count it knew stays
    /// known, dormant where the restore holds no setup of it.
    /// Throws `StarterRestoreRefusal` where no file of that name is
    /// the Starter, and a read error as it comes.
    public func restoreStarter(named name: String) throws {
        guard profiles.list().contains(name) else {
            throw StarterRestoreRefusal(name: name)
        }
        let stored = try profiles.read(name: name)
        guard stored.isStarterSetup else {
            throw StarterRestoreRefusal(name: name)
        }
        let known = stored.screenCounts.filter { $0 > 0 }
        let layout = StarterSetup.standardLayout(
            displays: state.workspaces.allDisplays,
            mainID: PositionalDisplays.liveMainID
        )
        // Ahead of the apply, whose switch would put windows back
        // where the last seed left them; every Starter file shares
        // this Standard, so its sizes go for all of them.
        forgetArrangementSession(.standard(StarterSetup.name))
        let claim = try landing {
            try materializeStandard(layout, as: { name }) { profile in
                for count in known { profile.admit(count: count) }
                // Ahead of the save's adoption, which would end an
                // owed crossing with the old file's values; past every
                // step that can throw but the write itself.
                forgetAppWideCapture(of: name)
            }
        }
        // After it: the apply files the old file's arrangement.
        forgetArrangementSession(.profile(name))
        recordLastUsed(named: name, count: liveFingerprints.count)
        // An open draft's baseline follows the rewritten file.
        profiles.onCapturedLive(name, .wholeLive)
        onLog("restored the Starter: \(name)")
        _ = try claim.get()
    }
}
