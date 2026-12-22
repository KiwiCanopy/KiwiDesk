import Foundation

/// The scan behind `AsyncOverrideLeakGuardTests` (#4171): which async
/// test functions reach an `await` while a process-wide override
/// they set is still held.
///
/// An override is every `static var …Override` Core declares, minus
/// the ones a class of its own rules (`exempt`). A function's effect
/// is followed through every call it makes by name, to a fixed point:
/// a helper declared in the same file, or once in the tree, called
/// unqualified. A helper's `defer` runs before it returns, so it
/// counts; an async test's own `defer` runs after its `await`, so it
/// does not. A suite's `init` runs before each test, so what it holds
/// every async test in the file starts with.
enum OverrideLeakScan {
    /// Fourth and fifth class in tests.md: pinned for the whole run,
    /// or restored to the value found, never cleared.
    static let exempt: Set<String> = ["override", "mainIDOverride"]

    struct Function {
        let name: String
        let isAsync: Bool
        let body: String
    }

    fileprivate enum Event {
        case set(String)
        case clear(String)
        case call(String)
        case wait
    }

    /// Every static override name Core declares under `sources`.
    static func overrideNames(in sources: [URL]) throws -> Set<String> {
        let declared = try NSRegularExpression(
            pattern:
                #"static (?:nonisolated\(unsafe\) )?var (\w*[oO]verride)\b"#
        )
        var names: Set<String> = []
        for file in sources {
            let text = try SourceScan.strippedSource(at: file) as NSString
            for match in declared.matches(
                in: text as String,
                range: NSRange(location: 0, length: text.length)
            ) {
                names.insert(text.substring(with: match.range(at: 1)))
            }
        }
        return names.subtracting(exempt)
    }

    /// `file:function` for each async function that reaches an
    /// `await` holding an override from `names`.
    static func leaks(
        in files: [URL],
        names: Set<String>
    ) throws -> [String] {
        let scan = try Scan(files: files, names: names)
        var leaks: [String] = []
        for (file, functions) in scan.parsed {
            let start =
                functions.contains { $0.name == "init" }
                ? scan.summary(of: Scan.Key(file: file, name: "init")).held
                : []
            for function in functions
            where function.isAsync && function.name != "init" {
                let key = Scan.Key(file: file, name: function.name)
                var held = start
                for event in scan.events(withoutDefers(function.body).body) {
                    switch event {
                    case .set(let name): held.insert(name)
                    case .clear(let name): held.remove(name)
                    case .call(let callee):
                        guard let target = scan.resolve(callee, from: file),
                            target != key
                        else { continue }
                        let effect = scan.summary(of: target)
                        held.subtract(effect.cleared)
                        held.formUnion(effect.held)
                    case .wait:
                        if !held.isEmpty {
                            leaks.append(
                                "\(file.lastPathComponent):\(function.name)"
                            )
                        }
                    }
                    if case .wait = event, !held.isEmpty { break }
                }
            }
        }
        return leaks.sorted()
    }

    /// The parsed tree and each function's net effect.
    private final class Scan {
        struct Key: Hashable {
            let file: URL
            let name: String
        }

        let parsed: [(URL, [Function])]
        private let declared: [String: [URL]]
        private let bodies: [Key: String]
        private let assign: NSRegularExpression
        private let call: NSRegularExpression
        private var memo: [Key: (held: Set<String>, cleared: Set<String>)] =
            [:]
        private var inProgress: Set<Key> = []

        init(files: [URL], names: Set<String>) throws {
            let alternatives = names.sorted().joined(separator: "|")
            assign = try NSRegularExpression(
                pattern: #"\b([A-Z]\w*)\.("# + alternatives
                    + #")\s*=(?!=)\s*(nil\b)?"#
            )
            call = try NSRegularExpression(pattern: #"(?<![.\w])(\w+)\("#)
            var parsed: [(URL, [Function])] = []
            var declared: [String: [URL]] = [:]
            var bodies: [Key: String] = [:]
            for file in files {
                let functions = OverrideLeakScan.functions(
                    in: try SourceScan.strippedSource(at: file)
                )
                parsed.append((file, functions))
                for function in functions {
                    declared[function.name, default: []].append(file)
                    bodies[Key(file: file, name: function.name)] =
                        function.body
                }
            }
            self.parsed = parsed
            self.declared = declared
            self.bodies = bodies
        }

        /// A call's target: in its own file, else declared once.
        func resolve(_ name: String, from file: URL) -> Key? {
            let local = Key(file: file, name: name)
            if bodies[local] != nil { return local }
            guard let only = declared[name], only.count == 1 else {
                return nil
            }
            return Key(file: only[0], name: name)
        }

        /// What `key` leaves set, and what it leaves cleared.
        func summary(of key: Key) -> (held: Set<String>, cleared: Set<String>)
        {
            if let known = memo[key] { return known }
            guard let body = bodies[key], !inProgress.contains(key) else {
                return ([], [])
            }
            inProgress.insert(key)
            defer { inProgress.remove(key) }
            var held: Set<String> = []
            var cleared: Set<String> = []
            let split = OverrideLeakScan.withoutDefers(body)
            for segment in [split.body] + split.defers {
                for event in events(segment) {
                    switch event {
                    case .set(let name):
                        held.insert(name)
                        cleared.remove(name)
                    case .clear(let name):
                        held.remove(name)
                        cleared.insert(name)
                    case .call(let callee):
                        guard let target = resolve(callee, from: key.file),
                            target != key
                        else { continue }
                        let effect = summary(of: target)
                        held.subtract(effect.cleared)
                        held.formUnion(effect.held)
                        cleared.subtract(effect.held)
                        cleared.formUnion(effect.cleared)
                    case .wait: continue
                    }
                }
            }
            memo[key] = (held, cleared)
            return (held, cleared)
        }

        /// `text`'s sets, clears, calls and awaits, in order.
        fileprivate func events(_ text: String) -> [Event] {
            let ns = text as NSString
            let all = NSRange(location: 0, length: ns.length)
            var found: [(Int, Event)] = []
            for match in assign.matches(in: text, range: all) {
                let name =
                    ns.substring(with: match.range(at: 1)) + "."
                    + ns.substring(with: match.range(at: 2))
                let isClear = match.range(at: 3).location != NSNotFound
                found.append(
                    (match.range.location, isClear ? .clear(name) : .set(name))
                )
            }
            for match in call.matches(in: text, range: all) {
                found.append(
                    (
                        match.range.location,
                        .call(ns.substring(with: match.range(at: 1)))
                    )
                )
            }
            for match in ns.ranges(of: #"\bawait\b"#) {
                found.append((match.location, .wait))
            }
            return found.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }
}

extension NSString {
    /// Every match of `pattern`.
    fileprivate func ranges(of pattern: String) -> [NSRange] {
        var found: [NSRange] = []
        var from = 0
        while from < length {
            let range = range(
                of: pattern,
                options: .regularExpression,
                range: NSRange(location: from, length: length - from)
            )
            guard range.location != NSNotFound else { break }
            found.append(range)
            from = range.location + max(range.length, 1)
        }
        return found
    }
}
