import Foundation
import Testing

/// A process-wide override an async test holds across an `await`
/// reaches every suite the runner interleaves on the main actor
/// meanwhile (#4171): a core with no pin of its own read another
/// suite's Spaces. An async test clears each `NativeSpaces.*Override`
/// or `WMBridge.*Override` it set, directly or through a helper,
/// before its first `await`; a topology belongs on its own core.
///
/// A helper counts by name when it is declared in the same file or
/// once in the tree, and called unqualified. A `defer` clear runs at
/// exit, so it is no clear here. Residue: an `await` inside a task a
/// synchronous test starts, and a helper reached through a qualified
/// call, are outside the scan.
@Suite(
    "Async tests drop process-wide overrides before awaiting",
    .tags(.census)
)
struct AsyncOverrideLeakGuardTests {
    private static let tests = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Tests")
    private static let owners = #"\b(?:NativeSpaces|WMBridge)\.\w+Override"#

    struct Function {
        let name: String
        let isAsync: Bool
        let body: String
    }

    @Test("no async test awaits while it holds an override")
    func noOverrideHeldAcrossAnAwait() throws {
        let leaks = try Self.leaks(
            in: SourceScan.censusSources(under: Self.tests)
        )
        #expect(leaks == [])
    }

    /// The scan itself: a held override reds, through a helper too,
    /// and a clear before the `await` passes while a `defer` does not.
    @Test("the scan tells a held override from a released one")
    func scanReadsTheShapes() throws {
        let file = testTemporaryDirectory.appendingPathComponent(
            "LeakShapes-\(UUID().uuidString).swift"
        )
        defer { try? FileManager.default.removeItem(at: file) }
        // Spelled in pieces, so the tree scan never reads this text.
        let o = "Over" + "ride"
        let text = """
            func pinIt() { NativeSpaces.spaces\(o) = [] }
            func clearIt() { WMBridge.classResolver\(o) = nil }
            func direct() async {
                NativeSpaces.spaces\(o) = []
                defer { NativeSpaces.spaces\(o) = nil }
                await work()
            }
            func helper() async {
                pinIt()
                await work()
            }
            func released() async {
                WMBridge.classResolver\(o) = { _ in nil }
                clearIt()
                await work()
            }
            func perCore() async {
                core.desktopMemory.topology.pinnedSpaces = []
                await work()
            }
            func synchronous() {
                NativeSpaces.spaces\(o) = []
            }
            """
        try Data(text.utf8).write(to: file)
        let name = file.lastPathComponent
        let leaks = try Self.leaks(in: [file])
        #expect(leaks == ["\(name):direct", "\(name):helper"])
    }

    /// `file:function` for each async function holding an override
    /// it set across its first `await`.
    static func leaks(in files: [URL]) throws -> [String] {
        let set = try NSRegularExpression(
            pattern: owners + #"\s*=(?!\s*nil\b)"#
        )
        let clear = try NSRegularExpression(
            pattern: owners + #"\s*=\s*nil\b"#
        )
        var parsed: [(URL, [Function])] = []
        var declared: [String: Int] = [:]
        var setters: [String: Set<URL>] = [:]
        var clearers: [String: Set<URL>] = [:]
        for file in files {
            let functions = Self.functions(
                in: try SourceScan.strippedSource(at: file)
            )
            parsed.append((file, functions))
            for function in functions {
                declared[function.name, default: 0] += 1
                if has(set, in: function.body) {
                    setters[function.name, default: []].insert(file)
                } else if has(clear, in: function.body) {
                    clearers[function.name, default: []].insert(file)
                }
            }
        }
        func names(_ found: [String: Set<URL>], _ file: URL) -> [String] {
            found.filter { $0.value.contains(file) || declared[$0.key] == 1 }
                .map(\.key)
        }
        var leaks: [String] = []
        for (file, functions) in parsed {
            let setNames = names(setters, file)
            let clearNames = names(clearers, file)
            for function in functions where function.isAsync {
                let body = withoutDefers(function.body) as NSString
                var starts = positions(of: set, in: body)
                for name in setNames where name != function.name {
                    starts += positions(of: try call(name), in: body)
                }
                guard let start = starts.min() else { continue }
                let wait = body.range(
                    of: #"\bawait\b"#,
                    options: .regularExpression,
                    range: NSRange(
                        location: start,
                        length: body.length - start
                    )
                )
                guard wait.location != NSNotFound else { continue }
                let between = body.substring(
                    with: NSRange(
                        location: start,
                        length: wait.location - start
                    )
                )
                var cleared = has(clear, in: between)
                for name in clearNames where !cleared {
                    cleared = has(try call(name), in: between)
                }
                if !cleared {
                    leaks.append("\(file.lastPathComponent):\(function.name)")
                }
            }
        }
        return leaks.sorted()
    }

    /// An unqualified call of `name`.
    private static func call(_ name: String) throws -> NSRegularExpression {
        try NSRegularExpression(
            pattern: #"(?<![.\w])"# + name + #"\("#
        )
    }

    private static func has(_ regex: NSRegularExpression, in text: String)
        -> Bool
    {
        regex.firstMatch(
            in: text,
            range: NSRange(location: 0, length: (text as NSString).length)
        ) != nil
    }

    private static func positions(
        of regex: NSRegularExpression,
        in text: NSString
    ) -> [Int] {
        regex.matches(
            in: text as String,
            range: NSRange(location: 0, length: text.length)
        ).map(\.range.location)
    }

    /// Every `func` with a body, nested ones included.
    static func functions(in text: String) -> [Function] {
        let characters = Array(text)
        var found: [Function] = []
        var index = 0
        while index < characters.count {
            guard starts(characters, at: index, "func ") else {
                index += 1
                continue
            }
            index += 5
            let name = String(
                characters[index...].prefix {
                    $0.isLetter || $0.isNumber || $0 == "_"
                }
            )
            var cursor = index + name.count
            while cursor < characters.count, characters[cursor] != "(" {
                cursor += 1
            }
            _ = SourceScan.balanced(
                characters,
                from: &cursor,
                open: "(",
                close: ")"
            )
            var signature = ""
            while cursor < characters.count,
                characters[cursor] != "{",
                characters[cursor] != "}"
            {
                signature.append(characters[cursor])
                cursor += 1
            }
            guard cursor < characters.count, characters[cursor] == "{",
                let body = SourceScan.balanced(
                    characters,
                    from: &cursor,
                    open: "{",
                    close: "}"
                )
            else { continue }
            let isAsync =
                signature.range(
                    of: #"\basync\b"#,
                    options: .regularExpression
                ) != nil
            found.append(Function(name: name, isAsync: isAsync, body: body))
        }
        return found
    }

    /// `text` without its `defer { … }` blocks.
    static func withoutDefers(_ text: String) -> String {
        let characters = Array(text)
        var kept = ""
        var index = 0
        while index < characters.count {
            if starts(characters, at: index, "defer") {
                var cursor = index + 5
                if SourceScan.balanced(
                    characters,
                    from: &cursor,
                    open: "{",
                    close: "}"
                ) != nil {
                    index = cursor
                    continue
                }
            }
            kept.append(characters[index])
            index += 1
        }
        return kept
    }

    /// Whether `word` begins at `index` after a non-identifier.
    private static func starts(
        _ characters: [Character],
        at index: Int,
        _ word: String
    ) -> Bool {
        if index > 0 {
            let before = characters[index - 1]
            if before.isLetter || before.isNumber || before == "_" {
                return false
            }
        }
        return characters[index...].starts(with: word)
    }
}
