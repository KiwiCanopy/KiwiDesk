import Foundation
import Testing

/// A process-wide override an async test holds across an `await`
/// reaches every suite the runner interleaves on the main actor
/// meanwhile (#4171). `OverrideLeakScan` states what is followed;
/// residue: a call through a qualified name or a trailing closure
/// alone, and an `await` inside a task a synchronous test starts.
@Suite(
    "Async tests drop process-wide overrides before awaiting",
    .tags(.census)
)
struct AsyncOverrideLeakGuardTests {
    private static let root = SourceScan.repoRoot(from: #filePath)

    private static func names() throws -> Set<String> {
        try OverrideLeakScan.overrideNames(
            in: SourceScan.censusSources(
                under: root.appendingPathComponent("Sources")
            )
        )
    }

    @Test("no async test awaits while it holds an override")
    func noOverrideHeldAcrossAnAwait() throws {
        let names = try Self.names()
        // A floor: the census reads Core's overrides, or passes empty.
        #expect(
            names.isSuperset(of: ["classResolverOverride", "reducedOverride"])
        )
        let leaks = try OverrideLeakScan.leaks(
            in: SourceScan.censusSources(
                under: Self.root.appendingPathComponent("Tests")
            ),
            names: names
        )
        #expect(leaks == [])
    }

    /// The scan itself, over the shapes it must tell apart. Spelled
    /// in pieces, so the tree scan never parses this text.
    @Test("the scan tells a held override from a released one")
    func scanReadsTheShapes() throws {
        let file = testTemporaryDirectory.appendingPathComponent(
            "LeakShapes-\(UUID().uuidString).swift"
        )
        defer { try? FileManager.default.removeItem(at: file) }
        let f = "fu" + "nc"
        let s = "NativeSpaces.spaces" + "Over" + "ride"
        let w = "WMBridge.classResolver" + "Over" + "ride"
        let text = """
            \(f) pinIt() { \(s) = [] }
            \(f) viaHelper() { pinIt() }
            \(f) clearIt() { \(s) = nil }
            \(f) scoped() { \(s) = []; defer { \(s) = nil } }
            \(f) direct() async { \(s) = []; await work() }
            \(f) twoHops() async { viaHelper(); await work() }
            \(f) released() async { pinIt(); clearIt(); await work() }
            \(f) deferred() async {
                \(s) = []; defer { \(s) = nil }; await work()
            }
            \(f) otherClear() async { \(s) = []; \(w) = nil; await work() }
            \(f) again() async {
                \(s) = []; \(s) = nil; await work(); \(s) = []; await work()
            }
            \(f) compared() async { #expect(\(s) == nil); await work() }
            \(f) helperScoped() async { scoped(); await work() }
            \(f) synchronous() { \(s) = [] }
            """
        try Data(text.utf8).write(to: file)
        let name = file.lastPathComponent
        let leaks = try OverrideLeakScan.leaks(
            in: [file],
            names: ["spacesOverride", "classResolverOverride"]
        )
        let expected = [
            "again", "deferred", "direct", "otherClear", "twoHops",
        ]
        .map { "\(name):\($0)" }
        #expect(leaks == expected)
    }

    /// A suite's `init` runs before each of its tests.
    @Test("an override a suite's init sets is held by its async tests")
    func initSetIsHeld() throws {
        let file = testTemporaryDirectory.appendingPathComponent(
            "LeakInit-\(UUID().uuidString).swift"
        )
        defer { try? FileManager.default.removeItem(at: file) }
        let f = "fu" + "nc"
        let s = "NativeSpaces.spaces" + "Over" + "ride"
        let text = """
            struct Suite {
                in\("it")() { \(s) = [] }
                \(f) waits() async { await work() }
            }
            """
        try Data(text.utf8).write(to: file)
        let leaks = try OverrideLeakScan.leaks(
            in: [file],
            names: ["spacesOverride"]
        )
        #expect(leaks == ["\(file.lastPathComponent):waits"])
    }
}
