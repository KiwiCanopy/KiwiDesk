import Foundation

/// `export_log <path> [range]` (#4364): Settings' log export, whose
/// reply waits for the file. Replies are English, a CLI contract
/// (core-boundaries.md).
extension KiwiCore {
    nonisolated public static let exportLogCommand =
        SlowCommand.exportLog.rawValue

    /// Reads the log for `range` off the main actor and writes it to
    /// `url`; the Settings buttons and the verb share it.
    public func exportLog(
        _ range: LogExport.Range,
        to url: URL
    ) async -> Result<LogExport.Outcome, LogExport.Failure> {
        let query = appVerbs.logQuery
        let header = logExportHeader
        return await BlockingCall.run(qos: .userInitiated) {
            Result { () throws(LogExport.Failure) in
                try query.export(range, to: url, header: header)
            }
        }
    }

    func runExportLog(_ args: [JSONValue]) -> CommandResponse {
        guard let path = args.first?.stringValue, !path.isEmpty else {
            return .fail("expected a file path")
        }
        guard path.hasPrefix("/") else {
            return .fail("expected an absolute path: \(path)")
        }
        guard args.count <= 2 else {
            return .fail("expected a path and a range")
        }
        var choice = LogExport.Choice.last15Minutes
        if args.count == 2 {
            guard
                let named = args[1].stringValue
                    .flatMap(LogExport.Choice.init)
            else { return .expected(LogExport.Choice.self) }
            choice = named
        }
        return replyLater(.exportLog, args) { core in
            Self.logExportReply(
                await core.exportLog(
                    choice.range,
                    to: URL(fileURLWithPath: path)
                ),
                path: path
            )
        }
    }

    private static func logExportReply(
        _ outcome: Result<LogExport.Outcome, LogExport.Failure>,
        path: String
    ) -> CommandResponse {
        switch outcome {
        case .success(.written(let lines)):
            return .ok(
                .object([
                    "path": .string(path),
                    "lines": .number(Double(lines)),
                ])
            )
        case .success(.empty):
            return .fail(
                "the log has no KiwiDesk entries in that time range; "
                    + "no file was written"
            )
        case .failure(.toolFailed(_, let stderr)):
            let reason = stderr.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            return .fail("macOS did not hand over the log: \(reason)")
        case .failure(.writeFailed):
            return .fail("could not write \(path)")
        }
    }
}
