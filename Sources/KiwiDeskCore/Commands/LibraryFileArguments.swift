import Foundation

/// The arguments of the verbs that write or read one look or palette
/// file (#4361): an entry's name where the verb takes one, then an
/// absolute path, with the flag anywhere.
enum LibraryFileArguments {
    case success(name: String, url: URL, flagged: Bool)
    case failure(CommandResponse)

    /// `named` is what a missing name is called; nil where the verb
    /// takes a path alone.
    @MainActor
    init(_ args: [JSONValue], named: String?, flag: String? = nil) {
        var rest = args
        var flagged = false
        if let flag {
            rest.removeAll { $0.stringValue == flag }
            flagged = rest.count < args.count
        }
        var name = ""
        if let named {
            guard let typed = KiwiCore.libraryName(rest) else {
                self = .failure(.fail("expected a \(named) name"))
                return
            }
            name = typed
            rest.removeFirst()
        }
        // The flag is out already, so any second argument is refused.
        let parsed = KiwiCore.backupArguments(rest, flag: flag ?? "")
        guard case .success(let (url, _)) = parsed else {
            self = .failure(parsed.refusal)
            return
        }
        self = .success(name: name, url: url, flagged: flagged)
    }
}

extension KiwiCore {
    /// The first argument, trimmed; nil when nothing is left.
    nonisolated static func libraryName(_ args: [JSONValue]) -> String? {
        let name = args.first?.stringValue
            .map(LibraryNameVerdict.normalized)
        return name?.isEmpty == false ? name : nil
    }
}
