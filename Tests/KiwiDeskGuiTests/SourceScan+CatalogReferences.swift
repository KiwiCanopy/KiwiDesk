import Foundation

/// Where a render site names a catalog declaration (#4315): through
/// `SettingsCatalog.<container>`, or through a file-local name bound
/// to one. A bare `.name` is not enough, since a setting may share
/// the name.
extension SourceScan {
    /// Each container's members that `source` reaches, by container.
    static func catalogReferences(
        in source: String,
        containers: Set<String>
    ) -> [String: Set<String>] {
        var found: [String: Set<String>] = [:]
        func add(_ chain: String?, to container: String) {
            found[container, default: []].formUnion(
                allMatches(in: chain ?? "", pattern: #"(\w+)"#)
            )
        }
        let chain = #"((?:\s*\.\s*\w+)*)"#
        let root = #"SettingsCatalog\s*\.\s*(\w+)\b"#
        for match in allMatchGroups(
            in: source,
            pattern: root + chain,
            groups: [1, 2]
        ) {
            guard let container = match[1], containers.contains(container)
            else { continue }
            add(match[2], to: container)
        }
        let binding =
            #"\b(?:let|var)\s+(\w+)(?:\s*:[^=\n{]+)?"#
            + #"\s*(?:=|\{(?:\s*return\b)?)\s*"#
        for match in allMatchGroups(
            in: source,
            pattern: binding + root,
            groups: [1, 2]
        ) {
            guard let alias = match[1], let container = match[2],
                containers.contains(container)
            else { continue }
            for use in allMatches(
                in: source,
                pattern: #"(?<![\w.])\#(alias)\b"# + chain
            ) {
                add(use, to: container)
            }
        }
        return found
    }
}
