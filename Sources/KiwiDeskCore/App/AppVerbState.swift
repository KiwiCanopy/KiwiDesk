import Foundation

/// What the app verbs hold between a request and its late reply, and
/// the seams they reach this Mac through (#4364, #4366). Every seam
/// is pinned in both `makeTestCore` twins.
struct AppVerbState {
    /// Set by an arm, taken by `socketAnswer` in the same turn.
    var deferred: DeferredReply?
    /// Whether a socket takes this dispatch's reply.
    var socketListens = false
    /// The work still running, by command: one run at a time.
    var running: [String: Task<CommandResponse, Never>] = [:]
    /// The log query; the live one spawns `/usr/bin/log`.
    var logQuery = LogExport()
    /// Stores the language and shows it, as Settings does; nil is
    /// the system's.
    var setLanguage: @MainActor (String?) -> Void = {
        LocalizationPreference.write($0)
        LocalizationManager.shared.select($0)
    }
    /// Files what the boxed-in note shows afterwards (#2756).
    var fileShiftAnswer: @MainActor (ScreenShiftAnswer, String) -> Void = {
        $0.file(for: $1, in: AppDefaults.store)
    }
    /// The login item. The live pair asks `SMAppService` about the
    /// CALLING process, so no test may take it (#2092).
    var readAutoStart: () async -> AutoStartStatus =
        AutoStartManager.current
    var writeLoginItem: (Bool) async -> AutoStartStatus =
        AutoStartManager.setLoginItem
    var onTestDesk = TestDesk.isActive
    /// Screen Recording; the live one can make macOS ask (#4528).
    var pictures = PicturePermission()
    /// The `init.lua` the last load ran, nil before one, so an
    /// adoption sees an edit since (#4372).
    var ranInitLua: Data?
}

extension KiwiCore {
    /// Runs `work` and leaves its reply for the socket; a caller with
    /// no socket hears that it started, and the log hears a failure.
    func replyLater(
        _ slow: SlowCommand,
        _ args: [JSONValue],
        _ work: @escaping @MainActor (KiwiCore) async -> CommandResponse
    ) -> CommandResponse {
        let command = slow.rawValue
        guard appVerbs.running[command] == nil else {
            return .fail("\(command) is already running")
        }
        let task = Task { [weak self] () -> CommandResponse in
            guard let self else { return .fail("core unavailable") }
            let response = await work(self)
            appVerbs.running[command] = nil
            // The dispatch logged a start; the end is this one's.
            logFailure(of: command, args, response)
            return response
        }
        appVerbs.running[command] = task
        appVerbs.deferred = .later(task)
        return .ok(.object(["result": .string("started")]))
    }

    /// Runs `act`, which ends the process, once the reply was sent;
    /// a caller with no socket has its reply when this turn ends.
    func afterReply(_ act: @escaping @MainActor () -> Void) {
        guard !appVerbs.socketListens else {
            appVerbs.deferred = .afterSend(act)
            return
        }
        Task { act() }
    }

    /// The login item as this Mac has it, for Settings and
    /// `set_open_at_login`.
    public func readAutoStart() async -> AutoStartStatus {
        await appVerbs.readAutoStart()
    }

    /// Registers or removes the login item and reads it back.
    public func writeLoginItem(_ enabled: Bool) async -> AutoStartStatus {
        await appVerbs.writeLoginItem(enabled)
    }
}
