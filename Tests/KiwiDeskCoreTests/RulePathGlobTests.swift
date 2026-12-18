import Foundation
import Testing

/// Every `paths:` glob in a rule file's frontmatter matches at
/// least one file in the tree (#4007). A glob a rename left behind
/// matches nothing, so its rule file stops loading for the file it
/// was written for and nothing says so.
@Suite("Rule file path globs")
struct RulePathGlobTests {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // KiwiDeskCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // repo root
    }

    @Test("Every paths: glob matches a file")
    func everyGlobMatches() throws {
        let files = try trackedFiles()
        var dead: [String] = []
        var seen = 0
        for (name, globs) in try ruleGlobs() {
            for glob in globs {
                seen += 1
                let regex = try Regex(Self.pattern(for: glob))
                if !files.contains(where: { $0.wholeMatch(of: regex) != nil })
                {
                    dead.append("\(name): \(glob)")
                }
            }
        }
        #expect(dead.isEmpty, "globs matching no file: \(dead)")
        // A total-scan canary, for a parse that finds nothing.
        #expect(seen > 100, "only saw \(seen) globs")
    }

    @Test("The glob translation matches the loader's shapes")
    func translation() throws {
        func matches(_ glob: String, _ path: String) throws -> Bool {
            path.wholeMatch(of: try Regex(Self.pattern(for: glob)))
                != nil
        }
        #expect(try matches("a/**", "a/b/c.swift"))
        #expect(try matches("**/S*.swift", "a/b/Sky.swift"))
        #expect(try matches("**/S*.swift", "Sky.swift"))
        #expect(try matches("a/K+D*.swift", "a/K+Drag.swift"))
        #expect(try !matches("a/*.swift", "a/b/c.swift"))
        #expect(try !matches("a/K.swift", "a/KXswift"))
    }

    /// The glob as an anchored regex: `**/` spans any directories
    /// (or none), `**` anything, `*` and `?` stay inside one
    /// path component.
    static func pattern(for glob: String) -> String {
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

    /// The quoted list items of each rule file's frontmatter.
    private func ruleGlobs() throws -> [(String, [String])] {
        let root = repoRoot.appendingPathComponent(".claude/rules")
        let names = try FileManager.default
            .contentsOfDirectory(atPath: root.path)
            .filter { $0.hasSuffix(".md") }
            .sorted()
        #expect(names.count >= 15, "only found \(names.count) rules")
        return try names.map { name in
            let text = try String(
                contentsOf: root.appendingPathComponent(name),
                encoding: .utf8
            )
            let lines = text.split(
                separator: "\n",
                omittingEmptySubsequences: false
            )
            guard lines.first == "---" else { return (name, []) }
            let body = lines.dropFirst().prefix { $0 != "---" }
            let globs = body.compactMap { line -> String? in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("- \""), trimmed.hasSuffix("\"")
                else { return nil }
                return String(trimmed.dropFirst(3).dropLast())
            }
            return (name, globs)
        }
    }

    /// Repo-relative paths of every file, skipping build output,
    /// dependencies and nested worktrees.
    private func trackedFiles() throws -> [String] {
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
        return out
    }
}
