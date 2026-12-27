import Foundation

/// Command execution: the single entry point shared by the
/// Lua API, the CLI, and the IPC socket. Split from the
/// dispatch switch at the file ceiling.
extension KiwiCore {
    /// Runs one command. A failed command logs exactly once, here,
    /// save a query (#4003): a caller adds context, never the error.
    @discardableResult
    public func execute(
        _ command: String,
        args: [JSONValue] = []
    ) -> CommandResponse {
        let response = recordingStep(of: command) {
            dispatchCommand(command, args: args)
        }
        // Every command run inside a hotkey fire is tallied so
        // the hold-to-glide engine can decide eligibility from
        // what the press actually DID (#1056) — a binding's
        // body is opaque Lua, so this is the one honest signal.
        // The passthrough drops it outside a fire. This wrapper
        // is `dispatchCommand`'s ONE caller
        // (`HoldGlideEligibilitySeamTests`): a second dispatch entry
        // would run commands the tally never sees.
        keys.noteCommand(
            command,
            args: args,
            succeeded: response.isSuccess
        )
        logFailure(of: command, args, response)
        return response
    }

    /// One line per failed command, whichever door ran it: a bar
    /// menu or Settings action discards the reply (#4003). A query
    /// changes nothing, so its failure is the caller's to show.
    private func logFailure(
        of command: String,
        _ args: [JSONValue],
        _ response: CommandResponse
    ) {
        guard let error = response.error,
            APIReference.kind(ofName: command) != .query
        else { return }
        onLog("\(Self.loggedCall(command, args)): \(error)")
    }

    /// A failed command for the log, with the values a script's
    /// loop passed, since a refusal does not repeat them (#3033). A
    /// clipboard verb's, mistyped or not, are left out: a range has
    /// days, a list apps (#4167).
    static func loggedCall(
        _ command: String,
        _ args: [JSONValue]
    ) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard !args.isEmpty,
            !command.lowercased().hasPrefix("clipboard"),
            let data = try? encoder.encode(args),
            let text = String(data: data, encoding: .utf8)
        else { return command }
        return "\(command) \(text.prefix(200))"
    }

    /// Runs `body` as a layout undo step (#3515), save for a query,
    /// which changes nothing, and for undo and redo themselves.
    private func recordingStep(
        of command: String,
        _ body: () -> CommandResponse
    ) -> CommandResponse {
        guard !Self.layoutStepCommands.contains(command),
            APIReference.kind(ofName: command) != .query
        else { return body() }
        return recordingLayoutStep(command, body)
    }
}
