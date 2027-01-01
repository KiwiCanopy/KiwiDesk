import Foundation

/// A made-up desk for `scripts/desk-sizes`: one Python program stands
/// in for the owner's KiwiDesk and for `scripts/desk-io`, over a world
/// kept in a JSON file, so no real window, key or KiwiDesk is touched.
///
/// Desktop 1 holds Space 1 (windows 7, 8 and 9, of which 8 is never
/// narrower than 800, and a floating 5) and Space 2 (20, 21), Desktop 2
/// holds Space 1 again (30, 31), all Scrolling, and Space 3 (40), a BSP
/// one. A Space on a Desktop draws its one `slot`; one KiwiDesk was
/// quit and opened again draws 1439 everywhere.
struct DeskSizesStub {
    let root: URL
    let file: URL
    private var world: URL { root.appendingPathComponent("world.json") }
    private var app: URL { root.appendingPathComponent("KiwiDesk.app") }
    private var io: URL { root.appendingPathComponent("desk-io") }

    init() throws {
        root = testTemporaryDirectory.appendingPathComponent(
            "desk-sizes-\(UUID().uuidString)"
        )
        file = root.appendingPathComponent("sizes")
        let exe = app.appendingPathComponent("Contents/MacOS/KiwiDesk")
        try FileManager.default.createDirectory(
            at: exe.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        for tool in [exe, io] {
            try Data(Self.program(world.path).utf8).write(to: tool)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: tool.path
            )
        }
        try set([
            "desktop": 1, "active": "1", "idle": 9999, "held": [Int](),
            "calls": [String](), "sticks": false, "refuses": false,
            "closed": [Int](),
            "slots": [
                "1/1": 748, "1/2": 600, "2/1": 500, "2/3": 900,
            ],
            "rows": [
                "1/1": [7, 8, 9, 5], "1/2": [20, 21], "2/1": [30, 31],
                "2/3": [40],
            ],
        ])
    }

    func read() throws -> [String: Any] {
        let data = try Data(contentsOf: world)
        return try JSONSerialization.jsonObject(with: data)
            as? [String: Any] ?? [:]
    }

    func set(_ changes: [String: Any]) throws {
        var now = (try? read()) ?? [:]
        now.merge(changes) { $1 }
        try JSONSerialization.data(withJSONObject: now).write(to: world)
    }

    /// The slot each Space draws, by "<Desktop>/<Space>".
    func slots() throws -> [String: Int] {
        try read()["slots"] as? [String: Int] ?? [:]
    }

    /// The commands KiwiDesk was sent, without the questions.
    func calls() throws -> [String] {
        try read()["calls"] as? [String] ?? []
    }

    /// A quit and a new start: every size set by hand is gone.
    func relaunch() throws {
        try set([
            "slots": Dictionary(
                uniqueKeysWithValues: slots().keys.map { ($0, 1439) }
            ),
            "calls": [String](),
        ])
    }

    func run(_ verb: String) throws -> ScriptRun {
        try spawn(
            "/usr/bin/env",
            [
                "python3",
                scriptFixtureRepoRoot()
                    .appendingPathComponent("scripts/desk-sizes").path,
                verb, app.path, file.path,
            ],
            environment: ProcessInfo.processInfo.environment.merging(
                ["KIWIDESK_DESK_IO": io.path, "KIWIDESK_DESK_PACE": "0"]
            ) { $1 }
        )
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    private static func program(_ world: String) -> String {
        #"""
        #!/usr/bin/env python3
        import json, sys
        PATH = "\#(world)"
        w = json.load(open(PATH))
        verb, args = sys.argv[1], sys.argv[2:]
        rows = {k: [i for i in v if i not in w["closed"]]
                for k, v in w["rows"].items()}
        modes = {"1": "scrolling", "2": "scrolling", "3": "bsp"}
        here = f"{w['desktop']}/{w['active']}"

        def width(key, id):
            return 300 if id == 5 else max(w["slots"][key],
                                           800 if id == 8 else 0)

        if verb == "get_state":
            shown = lambda s: rows.get(f"{w['desktop']}/{s}", [])
            away = lambda s: [i for k, v in rows.items() for i in v
                              if k.endswith("/" + s)
                              and not k.startswith(f"{w['desktop']}/")]
            print(json.dumps({
                "desktop": w["desktop"], "active_space": w["active"],
                "spaces": [{"id": s, "mode": m, "windows": shown(s),
                            "focused": (shown(s) or [None])[0],
                            "away_windows": away(s)}
                           for s, m in modes.items()],
                "windows": [{"id": i, "floating": i == 5}
                            for s in modes for i in shown(s)],
                "away_windows": [{"id": i, "desktop": int(k[0])}
                                 for k, v in rows.items() for i in v
                                 if int(k[0]) != w["desktop"]]}))
        elif verb == "frames":
            print(json.dumps({str(i): [width(k, i), 1000]
                              for k, v in rows.items() for i in v}))
        elif verb == "idle":
            print(w["idle"])
        elif verb == "keys":
            print(*w["held"])
        else:
            w["calls"].append(" ".join([verb, *args]))
            if verb == "focus_desktop":
                w["desktop"] = int(args[0])
                if w["sticks"]:
                    w["held"].append(59)
            elif verb == "release":
                w["held"] = [k for k in w["held"] if str(k) not in args]
            elif verb == "focus_space":
                w["active"] = args[0]
            elif verb == "resize" and not w["refuses"]:
                w["slots"][here] += int(args[1])
            json.dump(w, open(PATH, "w"))
            if verb == "resize" and w["refuses"]:
                sys.exit("resize: refused")
        """#
    }
}
