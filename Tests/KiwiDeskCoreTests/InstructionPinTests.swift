import Foundation
import Testing

/// The two pins in `.claude/` that fail *silently* when they rot.
///
/// `RuleCitationTests` resolves what an instruction file cites in
/// its prose. This resolves the two things it cannot see:
///
/// 1. A **`paths:` entry that matches no file** (#4007). The
///    loader matches a glob against the file being edited; an
///    entry matching nothing is indistinguishable from an entry
///    whose file is simply not open. So a rule pinned to a file —
///    `os-private-apis.md` reaches `AX/AXHelper.swift` so the
///    `@_silgen_name` carve-out arrives where the exemption lives
///    — stops arriving the day that file is renamed, and nothing
///    says so. A glob is resolved too: a rename leaves it dead the
///    same way, and a rule written for a file that does not exist
///    yet waits for that file.
/// 2. A **deleted agent**. `subagents.md` loads when an agent file
///    is added or edited, so its roster table is on screen then;
///    `rm` matches no glob, so it is not. The table is the one
///    place a removed agent lingers.
@Suite("Instruction file pins", .tags(.census))
struct InstructionPinTests {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // KiwiDeskCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // repo root
    }

    private var claude: URL {
        repoRoot.appendingPathComponent(".claude")
    }

    @Test("Every paths: entry matches a file")
    func pathEntriesMatch() throws {
        let files = try repoFiles()
        var dead: [String] = []
        for (file, text) in try documents(in: "rules") {
            let entries = Self.pathEntries(text)
            // A block the parser reads as empty would pass for the
            // wrong reason, so every file that has one owes entries.
            if text.contains("\npaths:\n") {
                #expect(!entries.isEmpty, "\(file): no paths: parsed")
            }
            for entry in entries {
                let glob = try Regex(Self.globPattern(entry))
                if !files.contains(where: {
                    $0.wholeMatch(of: glob) != nil
                }) {
                    dead.append("\(file): \(entry)")
                }
            }
        }
        #expect(dead.isEmpty, "paths: entries matching nothing: \(dead)")
    }

    @Test("The glob translation matches the loader's shapes")
    func globTranslation() throws {
        func matches(_ glob: String, _ path: String) throws -> Bool {
            path.wholeMatch(of: try Regex(Self.globPattern(glob)))
                != nil
        }
        #expect(try matches("a/**", "a/b/c.swift"))
        #expect(try matches("**/S*.swift", "a/b/Sky.swift"))
        #expect(try matches("**/S*.swift", "Sky.swift"))
        #expect(try matches("a/K+D*.swift", "a/K+Drag.swift"))
        #expect(try !matches("a/*.swift", "a/b/c.swift"))
        #expect(try !matches("a/K.swift", "a/KXswift"))
        #expect(try matches("a/b?.swift", "a/bc.swift"))
        #expect(try !matches("a?b", "a/b"))
    }

    @Test("The roster and the directory agree, both ways")
    func rosterMatchesDirectory() throws {
        let roster = try String(
            contentsOf:
                claude
                .appendingPathComponent("rules")
                .appendingPathComponent("subagents.md"),
            encoding: .utf8
        )
        let onDisk = Set(
            try documents(in: "agents").map { name, _ in
                (name as NSString).deletingPathExtension
            }
        )
        let listed = Set(Self.rosterRowNames(roster))
        // Both sets derive from the tree — neither is hand-listed
        // here, which is what keeps this from being a tautology.
        #expect(!onDisk.isEmpty, "no agents found")
        #expect(!listed.isEmpty, "no roster rows parsed")
        // Set equality, not containment. Containment in either
        // direction alone is inert against the failure it names:
        // checking only that every agent is listed lets a deleted
        // agent take itself out of the comparison, which is
        // precisely the rot the roster is exposed to (`rm` matches
        // no glob, so subagents.md never loads to be corrected).
        let stale = listed.subtracting(onDisk).sorted()
        let unlisted = onDisk.subtracting(listed).sorted()
        #expect(stale.isEmpty, "roster rows with no agent: \(stale)")
        #expect(
            unlisted.isEmpty,
            "agents missing a roster row: \(unlisted)"
        )
    }

    /// Every `.md` under `.claude/<directory>`, as (name, text).
    private func documents(
        in directory: String
    ) throws -> [(String, String)] {
        let root = claude.appendingPathComponent(directory)
        let names = try FileManager.default
            .contentsOfDirectory(atPath: root.path)
            .filter { $0.hasSuffix(".md") }
            .sorted()
        #expect(!names.isEmpty, "no .md files in \(directory)")
        return try names.map { name in
            (
                name,
                try String(
                    contentsOf: root.appendingPathComponent(name),
                    encoding: .utf8
                )
            )
        }
    }

    /// A `paths:` glob as an anchored regex: `**/` spans any
    /// directories (or none), `**` anything, `*` and `?` stay
    /// inside one path component. Any other syntax is matched
    /// literally, so an entry using it reds rather than passes.
    static func globPattern(_ glob: String) -> String {
        var out = ""
        var rest = Substring(glob)
        while let char = rest.first {
            if rest.hasPrefix("**/") {
                out += "(?:.*/)?"
                rest = rest.dropFirst(3)
            } else if rest.hasPrefix("**") {
                out += ".*"
                rest = rest.dropFirst(2)
            } else {
                switch char {
                case "*": out += "[^/]*"
                case "?": out += "[^/]"
                default:
                    out += NSRegularExpression.escapedPattern(
                        for: String(char)
                    )
                }
                rest = rest.dropFirst()
            }
        }
        return out
    }

    /// Repo-relative paths of every file on disk, skipping build
    /// output, dependencies and nested worktrees. Ignored files
    /// count, so only a clean checkout (CI's) is authoritative.
    private func repoFiles() throws -> [String] {
        let skipped: Set = [".git", ".build", "node_modules", "worktrees"]
        let rootPath = repoRoot.standardizedFileURL.path + "/"
        guard
            let walk = FileManager.default.enumerator(
                at: repoRoot,
                includingPropertiesForKeys: [.isDirectoryKey]
            )
        else { return [] }
        var out: [String] = []
        for case let url as URL in walk {
            let isDirectory =
                try url.resourceValues(forKeys: [.isDirectoryKey])
                .isDirectory ?? false
            if isDirectory {
                if skipped.contains(url.lastPathComponent) {
                    walk.skipDescendants()
                }
                continue
            }
            let path = url.standardizedFileURL.path
            if path.hasPrefix(rootPath) {
                out.append(String(path.dropFirst(rootPath.count)))
            }
        }
        #expect(!out.isEmpty, "the walk found no files")
        return out
    }

    /// The quoted entries of a leading `paths:` YAML block.
    ///
    /// Stops at the first key that is not a list item, so a later
    /// frontmatter key cannot leak its values in. Comment lines are
    /// skipped — several rule files comment inside the block.
    static func pathEntries(_ text: String) -> [String] {
        var out: [String] = []
        var inPaths = false
        for line in text.split(
            separator: "\n",
            omittingEmptySubsequences: false
        ) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed == "---" && inPaths { break }
            if trimmed.hasPrefix("#") { continue }
            if trimmed == "paths:" {
                inPaths = true
                continue
            }
            guard inPaths else { continue }
            guard trimmed.hasPrefix("- ") else {
                if !trimmed.isEmpty { break }
                continue
            }
            let value =
                trimmed
                .dropFirst(2)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            if !value.isEmpty { out.append(value) }
        }
        return out
    }

    /// The backticked name in the first cell of each roster row.
    ///
    /// Reads the table rather than every backticked span in the
    /// document: the file names scripts, tool names and prose
    /// symbols in backticks too, and a walk that swept those up
    /// would call any of them an agent.
    static func rosterRowNames(_ text: String) -> [String] {
        text.split(separator: "\n").compactMap { line in
            guard line.hasPrefix("| `") else { return nil }
            let cell = line.dropFirst(2)
            guard
                let open = cell.firstIndex(of: "`"),
                let close = cell[cell.index(after: open)...]
                    .firstIndex(of: "`")
            else { return nil }
            let name = cell[cell.index(after: open)..<close]
            // A row's first cell is a bare agent name; anything
            // with a path separator or a space is another table.
            guard
                !name.isEmpty,
                !name.contains("/"),
                !name.contains(" ")
            else { return nil }
            return String(name)
        }
    }
}
