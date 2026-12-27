import Foundation
import Testing

@testable import KiwiDeskCore

/// The clipboard history's verbs (#4167): what each saves or deletes,
/// what `init.lua` may not do, and what no answer tells.
@Suite("Clipboard commands (#4167)")
@MainActor
struct ClipboardCommandTests {
    let core = makeTestCore()

    private let keys = FakeClipboardKeys()

    /// On the core's own folder, where the settings file looks for it.
    init() {
        core.clipboard.store = ClipboardStore(
            vault: core.clipboardVault,
            keys: keys,
            device: { "MAC-A" }
        )
    }

    @discardableResult
    func run(_ verb: String, _ args: JSONValue...) -> CommandResponse {
        core.execute("clipboard." + verb, args: args)
    }

    func start(_ texts: String...) async {
        core.clipboard.isLive = true
        #expect(run("switch_history", .bool(true)).isSuccess)
        #expect(await pollUntil { core.clipboard.status == .recording })
        for (place, text) in texts.enumerated() {
            _ = await core.clipboard.store.record(
                clipboardText(text, at: TimeInterval(place)),
                settings: core.clipboardSettings
            )
        }
    }

    func count() async -> Int? {
        try? await core.clipboard.store.items.count
    }

    private func object(_ answer: CommandResponse) -> [String: JSONValue] {
        guard case .object(let fields)? = answer.data else { return [:] }
        return fields
    }

    var current: [String: JSONValue] {
        object(run("current"))
    }

    var file: ClipboardSettings? {
        guard case .loaded(let found) = core.clipboard.file.read() else {
            return nil
        }
        return found
    }

    /// Every setter, none with its default.
    static let setters: [(String, [JSONValue])] = [
        ("set_remove_after", [.string("month")]),
        ("set_history_limit", [.number(5_000)]),
        ("set_skip_larger_than", [.number(7)]),
        ("set_merge_within", [.number(3)]),
        ("set_skip_apps", [.string("com.example.Vault"), .string("Notes")]),
        ("set_record_remote_copies", [.bool(false)]),
    ]

    static let changed: ClipboardSettings = {
        var out = ClipboardSettings()
        out.isEnabled = true
        out.removeAfter = .month
        out.historyLimit = 5_000
        out.skipLargerThan = 7
        out.mergeWithin = 3
        out.skipApps = ["com.example.vault", "notes"]
        out.recordsRemoteCopies = false
        return out
    }()

    @Test("the verbs that delete are marked, by name")
    func marks() {
        let marked = APIReference.entries.filter {
            $0.group == "clipboard" && APIReference.isDestructive($0)
        }
        #expect(
            Set(marked.map(\.name)) == [
                "switch_history", "clear_history", "set_remove_after",
                "set_history_limit", "use_default_settings",
            ]
        )
        let all = Set(APIReference.namespaces["clipboard"] ?? [])
        let set = all.filter { $0.hasPrefix("set_") }
        #expect(set == Set(Self.setters.map(\.0)))
    }

    @Test("a setter saves at once, and off it saves nothing")
    func saves() async {
        for (verb, args) in Self.setters {
            let answer = core.execute("clipboard." + verb, args: args)
            #expect(answer.error?.contains("switch_history") == true)
        }
        #expect(file == nil)
        await start()
        for (verb, args) in Self.setters {
            let answer = core.execute("clipboard." + verb, args: args)
            #expect(answer.isSuccess, "\(verb)")
        }
        #expect(file == Self.changed)
        #expect(core.clipboardSettings == Self.changed)
        guard case .object(let told)? = current["settings"] else {
            Issue.record("no settings")
            return
        }
        #expect(
            told == [
                "remove_after": .string("month"),
                "history_limit": .number(5_000),
                "skip_larger_than": .number(7), "merge_within": .number(3),
                "skip_apps": .array([
                    .string("com.example.vault"), .string("notes"),
                ]),
                "record_remote_copies": .bool(false),
            ]
        )
        #expect(
            Set(told.keys.map { "set_" + $0 }) == Set(Self.setters.map(\.0))
        )
        // One list, as Lua hands it; none at all clears it.
        #expect(run("set_skip_apps", .array([.string("a.b")])).isSuccess)
        #expect(file?.skipApps == ["a.b"])
        #expect(run("set_skip_apps").isSuccess)
        #expect(file?.skipApps == [])
    }

    /// The shared failure line repeats what a script passed.
    @Test("a refused verb logs no day and no app")
    func quietFailure() {
        var log = ""
        core.onLog = { log += $0 }
        run(
            "clear_history",
            .string("custom"),
            .bool(false),
            .string("2026-12-01")
        )
        run("set_skip_apps", .string("com.example.vault"))
        // A space for the dot, or a capital.
        core.execute(
            "clipboard",
            args: [.string("set_skip_apps"), .string("com.example.vault")]
        )
        core.execute(
            "Clipboard.set_skip_apps",
            args: [.string("com.example.vault")]
        )
        #expect(log.contains("clipboard.clear_history"))
        #expect(log.contains("clipboard.set_skip_apps"))
        #expect(!log.contains("2026"))
        #expect(!log.contains("vault"))
    }

    @Test("off deletes the history and says so until it is done")
    func switchOff() async {
        await start("kiwi")
        #expect(core.clipboardVault.hasHistory)
        run("clear_history", .string("last_hour"))
        #expect(await pollUntil { current["last_clear"] == .string("done") })
        let off = run("switch_history", .bool(false))
        #expect(object(off)["state"] == .string("deleting"))
        #expect(await pollUntil { !core.isDeletingClipboard })
        #expect(current["state"] == .string("off"))
        #expect(current["last_clear"] == .null)
        #expect(!core.clipboardVault.hasHistory)
        #expect(!run("switch_history").isSuccess)
    }

    @Test("a clear takes the range it names, favorites when told")
    func clear() async throws {
        await start("kiwi", "plum")
        let items = try await core.clipboard.store.items
        _ = await core.setClipboardFavorite(try #require(items.first).id, true)
        func clear(_ args: JSONValue...) async -> JSONValue? {
            let answer = core.execute("clipboard.clear_history", args: args)
            #expect(answer.isSuccess, "\(answer.error ?? "")")
            #expect(
                object(answer)["last_clear"] == .string("running")
            )
            _ = await pollUntil { core.clipboard.lastClear != .running }
            return current["last_clear"]
        }
        // Every item is of the fixture's day.
        #expect(
            await clear(
                .string("custom"),
                .bool(true),
                .string("2001-01-01"),
                .string("2001-01-02")
            ) == .string("done")
        )
        #expect(await count() == 2)
        #expect(await clear(.string("all")) == .string("done"))
        #expect(await count() == 1)
        #expect(await clear(.string("all"), .bool(true)) == .string("done"))
        #expect(await count() == 0)
    }

    @Test("a clear that names no clear range deletes nothing")
    func badRanges() async {
        #expect(run("clear_history", .string("all")).error != nil)
        await start("kiwi")
        let bad: [[JSONValue]] = [
            [], [.string("week")], [.string("custom")],
            [.string("all"), .string("yes")],
            [.string("all"), .bool(true), .string("2026-12-01")],
            [.string("custom"), .bool(true), .string("2026-12-01")],
            [
                .string("custom"), .bool(true), .string("2026-02-30"),
                .string("2026-12-01"),
            ],
            [
                .string("custom"), .bool(true), .string("1.12.2026"),
                .string("2026-12-01"),
            ],
        ]
        for args in bad {
            let answer = core.execute("clipboard.clear_history", args: args)
            #expect(!answer.isSuccess, "\(args)")
        }
        #expect(core.clipboard.lastClear == nil)
        #expect(await count() == 1)
    }

    @Test("a clear that failed is not reported as done")
    func failedClear() async {
        await start("kiwi")
        _ = await core.clipboard.store.deleteEverything()
        run("clear_history", .string("all"))
        #expect(await pollUntil { core.clipboard.lastClear == .failed })
        #expect(current["last_clear"] == .string("failed"))
    }

    @Test("the answer names a state and never what was copied")
    func currentKeys() async {
        #expect(current["state"] == .string("off"))
        await start("kiwi")
        run("clear_history", .string("last_hour"))
        #expect(
            Set(current.keys)
                == ["state", "reason", "last_clear", "settings"]
        )
        #expect(current["state"] == .string("recording"))
        #expect(current["reason"] == .null)
    }

    @Test("a locked key is named, and only retry asks it again")
    func retry() async {
        keys.failReads(errSecInteractionNotAllowed)
        core.clipboard.isLive = true
        #expect(run("retry").error?.contains("switch_history") == true)
        run("switch_history", .bool(true))
        #expect(await pollUntil { current["reason"] == .string("key") })
        #expect(current["state"] == .string("unavailable"))
        #expect(!run("clear_history", .string("all")).isSuccess)
        let asked = keys.reads
        keys.failReads(nil)
        #expect(run("retry").isSuccess)
        #expect(await pollUntil { core.clipboard.status == .recording })
        #expect(keys.reads > asked)
    }

    @Test("the defaults replace only settings that do not read")
    func defaults() async throws {
        await start("kiwi")
        #expect(run("set_remove_after", .string("month")).isSuccess)
        #expect(run("use_default_settings").error?.contains("retry") == true)
        try Data("{".utf8).write(to: core.clipboard.file.url)
        #expect(current["state"] == .string("recording"))
        #expect(current["reason"] == .string("settings"))
        // Trying again changes nothing while it records.
        let refused = run("set_history_limit", .number(1)).error
        #expect(refused?.contains("use_default_settings") == true)
        #expect(refused?.contains("retry") == false)
        #expect(run("use_default_settings").isSuccess)
        // The last ones read in this run, not the defaults.
        #expect(file?.removeAfter == .month)
    }

    @Test("settings that were never read are null, not the defaults")
    func neverRead() async throws {
        await start("kiwi")
        #expect(current["settings"] != .null)
        try Data("{".utf8).write(to: core.clipboard.file.url)
        core.clipboard.knowsStored = false
        #expect(current["settings"] == .null)
        let refused = run("set_history_limit", .number(1)).error
        #expect(refused?.contains("retry") == true)
    }

    @Test("a number is whole and not negative", arguments: [-1, 1.5])
    func numbers(value: Double) async {
        await start()
        for verb in [
            "set_history_limit", "set_skip_larger_than", "set_merge_within",
        ] {
            #expect(!run(verb, .number(value)).isSuccess)
        }
        #expect(file?.historyLimit == 1_000)
    }

    @Test("init.lua's line is said until a load leaves it out")
    func declared() {
        var loads = ClipboardOverrideLoads()
        #expect(!loads.declares(.historyLimit(1)))
        loads.begin()
        loads.set(.historyLimit(250))
        loads.finish()
        #expect(loads.declares(.historyLimit(1)))
        #expect(!loads.declares(.removeAfter(.day)))
        // The user's choice holds until the next load.
        loads.drop(.historyLimit(500))
        #expect(loads.inForce == ClipboardOverrides())
        #expect(loads.declares(.historyLimit(1)))
        loads.begin()
        loads.finish()
        #expect(!loads.declares(.historyLimit(1)))
    }
}
