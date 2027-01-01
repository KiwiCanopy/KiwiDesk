import Foundation

/// A made-up desk for `scripts/desk-sizes`: one Python program stands
/// in for the owner's KiwiDesk and for `scripts/desk-io`, over a world
/// kept in a JSON file, so no real window, key or KiwiDesk is touched.
/// A `python3` first on `PATH` answers the script's calls to both inside
/// the script's own process: a restore makes about fifty, and a process
/// start each cost every test seconds.
///
/// Desktop 1 holds Space 1 (windows 7, 8 and 9, of which 8 is never
/// narrower than 800, and a floating 5) and Space 2 (20, 21), Desktop 2
/// holds Space 1 again (30, 31), all Scrolling, and Space 3 (40, 41), a
/// BSP one. A Space on a Desktop draws its one `slot`, and a KiwiDesk
/// that was quit and opened again draws 1439 everywhere. `secondScreen`
/// moves Desktop 2 to a second screen with Spaces 4 and 5. What
/// `desk-io` measures is `drawn` where that is set, as of windows that
/// trail their layout, `blocked` the Desktops no switch reaches, and
/// `starting` how many questions find no KiwiDesk yet, and `most` what
/// an app allows its window.
struct DeskSizesStub {
    let root: URL
    let file: URL
    /// A swap's state file, as `swap-instance.sh` writes it.
    var swap: URL { root.appendingPathComponent("swap.state") }
    private var world: URL { root.appendingPathComponent("world.json") }
    var app: URL { root.appendingPathComponent("KiwiDesk.app") }
    private var io: URL { root.appendingPathComponent("desk-io") }
    private var shim: URL { root.appendingPathComponent("bin/python3") }

    private var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        let path = env["PATH"] ?? "/usr/bin:/bin"
        env["STUB_PATH"] = path
        env["PATH"] = shim.deletingLastPathComponent().path + ":" + path
        env["KIWIDESK_DESK_IO"] = io.path
        env["KIWIDESK_DESK_PACE"] = "0"
        return env
    }

    init() throws {
        root = testTemporaryDirectory.appendingPathComponent(
            "desk-sizes-\(UUID().uuidString)"
        )
        file = root.appendingPathComponent("kiwidesk-test-desk.sizes")
        let exe = app.appendingPathComponent("Contents/MacOS/KiwiDesk")
        try FileManager.default.createDirectory(
            at: exe.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: shim.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(Self.inProcess.utf8)
            .write(to: root.appendingPathComponent("in-process.py"))
        for (tool, text) in [
            (exe, Self.program(world.path)), (io, Self.program(world.path)),
            (shim, Self.fakePython),
        ] {
            try Data(text.utf8).write(to: tool)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: tool.path
            )
        }
        try set([
            "screens": [["display": 1, "numbers": [1, 2], "shown": 1]],
            "spaceOn": ["1": "1"], "active": "1", "focus": 7,
            "idle": 9999, "pointer": 9999, "blocked": [Int](), "starting": 0,
            "control": false, "calls": [String](),
            "sticks": false, "refuses": false, "vertical": false,
            "height": 1000, "closed": [Int](), "late": [Int](),
            "most": [String: Int](),
            "slots": ["1/1": 748, "1/2": 600, "2/1": 500, "2/3": 900],
            "rows": [
                "1/1": [7, 8, 9, 5], "1/2": [20, 21], "2/1": [30, 31],
                "2/3": [40, 41],
            ],
        ])
    }

    /// Screen 2 shows Desktop 3, which is empty, over Space 5; its
    /// Desktop 2 holds Space 4.
    func secondScreen() throws {
        try set([
            "screens": [
                ["display": 1, "numbers": [1], "shown": 1],
                ["display": 2, "numbers": [2, 3], "shown": 3],
            ],
            "spaceOn": ["1": "1", "2": "5"],
            "slots": ["1/1": 748, "2/4": 500],
            "rows": ["1/1": [7, 8, 9, 5], "2/4": [30, 31]],
        ])
    }

    /// The Desktop each screen shows, in screen order.
    func shown() throws -> [Int] {
        (try read()["screens"] as? [[String: Any]] ?? [])
            .compactMap { $0["shown"] as? Int }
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

    func run(_ verb: String, pace: String = "0") throws -> ScriptRun {
        var environment = self.environment
        environment["KIWIDESK_DESK_PACE"] = pace
        return try spawn(
            "/usr/bin/env",
            [
                "python3",
                scriptFixtureRepoRoot()
                    .appendingPathComponent("scripts/desk-sizes").path,
                verb, app.path, file.path,
            ],
            environment: environment
        )
    }

    /// Runs `line` with the functions of `scripts/owner-sizes.sh`.
    func swapping(_ line: String) throws -> ScriptRun {
        let lib = scriptFixtureRepoRoot()
            .appendingPathComponent("scripts/owner-sizes.sh").path
        return try spawn(
            "/bin/bash",
            ["-uc", ". \"$0\"; APP=$1 STATE=$2; \(line)"]
                + [lib, app.path, swap.path],
            environment: environment,
            scratch: root
        )
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    private static let fakePython = #"""
        #!/bin/sh
        PATH="$STUB_PATH" exec python3 \
            "$(dirname "$0")/../in-process.py" "$@"
        """#

    /// Runs the script named first, with every program it starts run
    /// here instead, as a module of its own.
    private static let inProcess = #"""
        import contextlib, io, runpy, subprocess, sys

        def run(words, **_):
            out, mine, status = io.StringIO(), sys.argv, 0
            sys.argv = [str(w) for w in words]
            try:
                with contextlib.redirect_stdout(out):
                    runpy.run_path(words[0], run_name="__main__")
            except SystemExit as end:
                status = end.code or 0
            finally:
                sys.argv = mine
            failed = isinstance(status, str)
            return subprocess.CompletedProcess(
                words, 1 if failed else status, out.getvalue(),
                status if failed else "")

        subprocess.run = run
        sys.argv = sys.argv[1:]
        runpy.run_path(sys.argv[0], run_name="__main__")
        """#

    private static func program(_ world: String) -> String {
        #"""
        #!/usr/bin/env python3
        import json, sys
        PATH = "\#(world)"
        w = json.load(open(PATH))
        verb, args = sys.argv[1], sys.argv[2:]
        gone = w["closed"]
        rows = {k: [i for i in v if i not in gone]
                for k, v in w["rows"].items()}
        modes = {"1": "scrolling", "2": "scrolling", "3": "bsp",
                 "4": "scrolling", "5": "bsp"}
        front = {str(s["display"]): s["shown"] for s in w["screens"]}
        place = lambda s: "2" if s in "45" and "2" in front else "1"

        def size(key, id):
            along = 300 if id == 5 else max(w["slots"][key],
                                            800 if id == 8 else 0)
            along = min(along, w["most"].get(str(id), along))
            return [1600, along] if w["vertical"] else [along, w["height"]]

        def shown(s):
            return [i for i in rows.get(f"{front[place(s)]}/{s}", [])
                    if i not in w["late"]]

        def away(s):
            return [i for k, v in rows.items() for i in v
                    if k.endswith("/" + s) and int(k[0]) not in front.values()]

        def out(x):
            print(json.dumps(x))

        if verb == "get_state" and w["starting"]:
            w["starting"] -= 1
            with open(PATH, "w") as f:
                json.dump(w, f)
            sys.exit("no answer")
        elif verb == "get_state":
            out({"desktop": front["1"], "active_space": w["active"],
                 "spaces": [{
                     "id": s, "mode": m, "windows": shown(s),
                     "focused": w["focus"] if w["focus"] in shown(s)
                     else (shown(s) or [None])[0],
                     "display": int(place(s)),
                     "shown": w["spaceOn"][place(s)] == s,
                     "away_windows": away(s)} for s, m in modes.items()],
                 "windows": [{"id": i, "floating": i == 5}
                             for s in modes for i in shown(s)],
                 "away_windows": [{"id": i, "desktop": int(k[0])}
                                  for k, v in rows.items() for i in v
                                  if int(k[0]) not in front.values()]})
        elif verb == "list_windows":
            key = f"{front[place(args[0])]}/{args[0]}"
            step = w["slots"][key]
            # Two tiles show, the focused one among them.
            row = shown(args[0])
            first = row.index(w["focus"]) if w["focus"] in row else 0
            first = max(0, min(first, len(row) - 2))
            at = [None] * first
            at += [(0, n * step) if w["vertical"] else (n * step, 0)
                   for n in range(2)] + [None] * 9
            out([{"id": i, "effective_float": i == 5,
                  "frame": p and dict(zip(
                      ("x", "y", "width", "height"),
                      [*p, *size(key, i)]))}
                 for i, p in zip(shown(args[0]), at)])
        elif verb == "frames":
            w["slots"] = w.get("drawn") or w["slots"]
            out({str(i): size(k, i) for k, v in rows.items() for i in v})
        elif verb == "desktops":
            out(w["screens"])
        elif verb in ("idle", "pointer"):
            print(w[verb])
        elif verb == "control":
            print("held" if w["control"] else "")
        else:
            w["calls"].append(" ".join([verb, *args]))
            if verb == "focus_desktop" and int(args[0]) in w["blocked"]:
                sys.exit("focus_desktop: refused")
            if verb == "focus_desktop":
                for s in w["screens"]:
                    if int(args[0]) in s["numbers"]:
                        s["shown"] = int(args[0])
                w["control"] = w["control"] or w["sticks"]
            elif verb == "release":
                w["control"] = False
            elif verb == "focus_space":
                w["active"] = w["spaceOn"][place(args[0])] = args[0]
            elif verb == "focus_window":
                w["focus"] = int(args[0])
            elif verb == "resize" and not w["refuses"]:
                # Along the scroll axis, whichever one it is given.
                key = f"{front[place(w['active'])]}/{w['active']}"
                was = size(key, w["focus"])[1 if w["vertical"] else 0]
                w["slots"][key] = was + int(args[1])
            with open(PATH, "w") as f:
                json.dump(w, f)
            if verb == "resize" and w["refuses"]:
                sys.exit("resize: refused")
        """#
    }
}
