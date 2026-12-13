import Foundation
import KiwiDeskCore

/// `kiwidesk look-schema`: prints the look vocabulary this build
/// reads (`LookSchema`) as JSON. The KiwiDesk-Looks sync workflow
/// runs it from each release's bundle and merges the output into
/// `schema/keys.json` (#3892); the verb and the output's shape are
/// that reader's contract (`LookSchemaContractTests`).
enum CLILookSchema {
    static let verb = "look-schema"

    static let usage = "usage: kiwidesk look-schema"

    static func run(_ arguments: [String]) -> Int32 {
        guard arguments.count == 2 else {
            FileHandle.standardError.write(Data("\(usage)\n".utf8))
            return 1
        }
        do {
            let data = try LookSchema.json(
                version: KiwiDeskVersion.semantic
            )
            FileHandle.standardOutput.write(data + Data("\n".utf8))
            return 0
        } catch {
            let line = "error: the look schema could not be written\n"
            FileHandle.standardError.write(Data(line.utf8))
            return 1
        }
    }
}
