import Foundation

/// `save_profile`, which says what it took from the file it wrote over.
extension KiwiCore {
    /// Saves the whole-live snapshot (#1179, #1790). Onto another
    /// existing profile the reply names each kind of own value that
    /// went (#4519); a claim that failed after the save landed names
    /// them in its error.
    func saveProfileCommand(_ args: [JSONValue]) -> CommandResponse {
        let name = args.first?.stringValue ?? ""
        let source = profiles.currentName
        let before = try? profiles.read(name: name)
        var answer = claimingProfileCommand(args, landed: "saved") { name in
            try self.persistProfile(named: name, modes: nil)
        }
        // By the file's name: a name in other letters is the same file.
        guard let before, before.name != source,
            let after = try? profiles.read(name: name)
        else { return answer }
        let replaced = before.ownValuesReplaced(in: after)
        guard !replaced.isEmpty else { return answer }
        guard answer.isSuccess else {
            answer.error =
                (answer.error ?? "") + "; replaced '\(name)''s own values: "
                + replaced.joined(separator: ", ")
            return answer
        }
        var data = answer.data?.objectValue ?? [:]
        data["replaced_own_values"] = .array(replaced.map(JSONValue.string))
        data["own_values_from"] = source.map(JSONValue.string) ?? .null
        answer.data = .object(data)
        return answer
    }
}
