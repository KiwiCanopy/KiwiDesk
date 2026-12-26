import Foundation
import Testing

/// `scripts/issue-release-state` in a scratch repository with real
/// tags, against a fake `gh` that keeps releases, milestones and
/// issues in one file (#4310). The fake filters as GitHub does,
/// creates a missing label when one is added, and refuses any call
/// it does not know.
struct IssueStateDesk {
    /// How an issue was closed.
    enum Closer {
        case hand(String?)
        case commit(String, repository: String = "o/r")
        case pull(String, base: String = "main")
    }

    let root: URL
    private var repo: URL { root.appendingPathComponent("repo") }
    private var bin: URL { root.appendingPathComponent("bin") }
    private var store: URL { root.appendingPathComponent("store.json") }

    /// 6.4.0 is published and 7.0.0 is the next open milestone.
    init() throws {
        root = testTemporaryDirectory.appendingPathComponent(
            "issue-state-\(UUID().uuidString)"
        )
        let files = FileManager.default
        for dir in [repo.appendingPathComponent("scripts"), bin] {
            try files.createDirectory(
                at: dir,
                withIntermediateDirectories: true
            )
        }
        try files.copyItem(
            at: scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/issue-release-state"),
            to: repo.appendingPathComponent("scripts/issue-release-state")
        )
        let gh = bin.appendingPathComponent("gh")
        try Data(Self.fake.utf8).write(to: gh)
        try files.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: gh.path
        )
        try save([
            "label": true, "releases": [], "issues": [:],
            "milestones": [
                ["number": 61, "title": "7.0.0", "state": "open"],
                ["number": 70, "title": "8.0.0", "state": "open"],
                ["number": 67, "title": "6.4.0", "state": "closed"],
                // Stale: open, yet older than the latest release.
                ["number": 60, "title": "6.3.9", "state": "open"],
                ["number": 71, "title": "Some day", "state": "open"],
            ],
        ])
        try git(["init", "-q", "-b", "main"])
        try land("base", at: 1000)
        try tag("v6.4.0")
        try publish("v6.4.0")
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    private var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = bin.path + ":" + (env["PATH"] ?? "/usr/bin:/bin")
        env["HOME"] = root.path
        env["GIT_CONFIG_GLOBAL"] = "/dev/null"
        env["GIT_CONFIG_SYSTEM"] = "/dev/null"
        env["FAKE_STORE"] = store.path
        env["GITHUB_ACTIONS"] = nil
        env["KIWIDESK_ISSUE_STATE_PAUSE"] = "0"
        for role in ["AUTHOR", "COMMITTER"] {
            env["GIT_\(role)_NAME"] = "t"
            env["GIT_\(role)_EMAIL"] = "t@t"
        }
        return env
    }

    @discardableResult
    func git(
        _ arguments: [String],
        at seconds: Int? = nil
    ) throws -> String {
        var env = environment
        if let seconds { env["GIT_COMMITTER_DATE"] = "@\(seconds) +0000" }
        let run = try spawn(
            "/usr/bin/git",
            arguments,
            environment: env,
            currentDirectory: repo
        )
        try #require(run.status == 0, "git \(arguments): \(run.stderr)")
        return run.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Commits on `main` and returns the sha.
    @discardableResult
    func land(_ subject: String, at seconds: Int = 2000) throws -> String {
        try git(
            ["commit", "-q", "--allow-empty", "-m", subject],
            at: seconds
        )
        return try git(["rev-parse", "HEAD"])
    }

    func tag(_ name: String) throws { try git(["tag", name]) }

    /// Marks the clone as one whose history ends at HEAD.
    func makeShallow() throws {
        try Data((try git(["rev-parse", "HEAD"]) + "\n").utf8)
            .write(to: repo.appendingPathComponent(".git/shallow"))
    }

    func publish(
        _ tag: String,
        draft: Bool = false,
        prerelease: Bool = false
    ) throws {
        try edit("releases") { (list: inout [[String: Any]]) in
            list.append([
                "tag_name": tag, "draft": draft, "prerelease": prerelease,
            ])
        }
    }

    func setMilestones(_ stones: [[String: Any]]) throws {
        try edit("milestones") { (list: inout [[String: Any]]) in
            list = stones
        }
    }

    func dropLabel() throws {
        try edit("label") { (known: inout Bool) in known = false }
    }

    /// Files a closed issue; `closedAt` is an ISO date.
    func close(
        _ number: Int,
        by closer: Closer,
        author: String? = "hajiboy95",
        bot: Bool = false,
        milestone: String? = nil,
        labelled: Bool = false,
        reason: String = "COMPLETED",
        state: String = "CLOSED",
        closedAt: String = "2026-12-20T00:00:00Z"
    ) throws {
        var event: [String: Any] = ["actor": ["login": "hajiboy95"]]
        event["closer"] = NSNull()
        switch closer {
        case .hand(let actor):
            event["actor"] = actor.map { ["login": $0] } ?? NSNull()
        case .commit(let sha, let repository):
            event["closer"] = [
                "__typename": "Commit", "oid": sha,
                "repository": ["nameWithOwner": repository],
            ]
        case .pull(let sha, let base):
            event["closer"] =
                [
                    "__typename": "PullRequest", "merged": true,
                    "baseRefName": base,
                    "repository": ["nameWithOwner": "o/r"],
                    "mergeCommit": ["oid": sha],
                ] as [String: Any]
        }
        let node: [String: Any] = [
            "number": number, "title": "t\(number)", "state": state,
            "stateReason": reason, "closedAt": closedAt,
            "author": author.map {
                ["__typename": bot ? "Bot" : "User", "login": $0]
            } ?? NSNull(),
            "milestone": milestone.map { ["title": $0] } ?? NSNull(),
            "labels": ["nodes": labelled ? [["name": "fixed-on-main"]] : []],
            "timelineItems": ["nodes": [event]],
        ]
        try edit("issues") { (issues: inout [String: Any]) in
            issues["\(number)"] = ["node": node, "comments": [String]()]
        }
    }

    func comment(_ number: Int, _ body: String) throws {
        try edit("issues") { (issues: inout [String: Any]) in
            var issue = issues["\(number)"] as? [String: Any] ?? [:]
            issue["comments"] = (0..<100).map { "\($0)" } + [body]
            issues["\(number)"] = issue
        }
    }

    /// Runs the script; `down` is a call the fake then refuses.
    func run(
        _ arguments: String...,
        down: String = ""
    ) throws -> ScriptRun {
        var env = environment
        env["FAKE_DOWN"] = down
        try? FileManager.default.removeItem(at: writeLog)
        return try spawn(
            repo.appendingPathComponent("scripts/issue-release-state").path,
            arguments,
            environment: env,
            currentDirectory: root
        )
    }

    private var writeLog: URL { root.appendingPathComponent("writes") }

    /// What the last run wrote, in order.
    var writes: [String] {
        ((try? String(contentsOf: writeLog, encoding: .utf8)) ?? "")
            .split(separator: "\n").map(String.init)
    }

    private func save(_ value: [String: Any]) throws {
        try JSONSerialization.data(withJSONObject: value).write(to: store)
    }

    private func edit<Value>(
        _ key: String,
        _ change: (inout Value) -> Void
    ) throws {
        let data = try Data(contentsOf: store)
        var all = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        var value = try #require(all[key] as? Value)
        change(&value)
        all[key] = value
        try save(all)
    }

    private static let fake = #"""
        #!/usr/bin/env python3
        import json, os, re, sys
        path = os.environ["FAKE_STORE"]
        down = os.environ["FAKE_DOWN"]
        with open(path) as file:
            store = json.load(file)
        args = sys.argv[1:]
        LABEL = "fixed-on-main"

        def answer(value):
            print(json.dumps(value))
            sys.exit(0)

        def wrote(what):
            if down and what.startswith(down):
                sys.exit("gh: HTTP 502")
            with open(path, "w") as file:
                json.dump(store, file)
            log = os.path.join(os.path.dirname(path), "writes")
            with open(log, "a") as file:
                file.write(what + "\n")
            answer({})

        def paged(items):
            # One item to a page: a reader of the first alone fails.
            answer([[item] for item in items] or [[]])

        def has(node):
            return LABEL in [l["name"] for l in node["labels"]["nodes"]]

        if args[0] != "api":
            sys.exit("unknown gh call")
        args = args[1:]
        base = "repos/{owner}/{repo}"
        home = {"nameWithOwner": "o/r",
                "defaultBranchRef": {"name": "main"}}
        nodes = {k: v["node"] for k, v in store["issues"].items()}
        if args[0] == "graphql":
            if args[1:5] != ["-F", "owner={owner}", "-F", "name={repo}"]:
                sys.exit("no repository named")
            given = dict(a.split("=", 1) for a in args[5:] if "=" in a)
            if "number" in given:
                answer({"data": {"repository": dict(
                    home, issue=nodes[given["number"]])}})
            if "--paginate" not in args or "--slurp" not in args:
                sys.exit("one page only")
            picked = list(nodes.values())
            if given.get("labels[]"):
                picked = [n for n in picked if has(n)]
            if given.get("states[]"):
                picked = [n for n in picked
                          if n["state"] == given["states[]"]]
            answer([
                {"data": {"repository": dict(
                    home, issues={"nodes": page})}}
                for page in [[n] for n in picked] or [[]]
            ])
        if args[:2] == ["--paginate", "--slurp"]:
            if args[2] == base + "/releases?per_page=100":
                paged(store["releases"])
            if args[2] == base + "/milestones?state=all&per_page=100":
                paged(store["milestones"])
            found = re.fullmatch(
                re.escape(base) + r"/issues/(\d+)/comments\?per_page=100",
                args[2])
            if found:
                paged([{"body": b} for b in
                       store["issues"][found[1]]["comments"]])
        if args == [f"{base}/labels/{LABEL}"]:
            if not store["label"]:
                sys.exit("gh: Not Found (HTTP 404)")
            answer({"name": LABEL})
        body = json.load(sys.stdin) if "--input" in args else None
        found = args[0] == "-X" and re.fullmatch(
            re.escape(base) + r"/issues/(\d+)(/.*)?", args[2])
        if found:
            number, rest, verb = found[1], found[2], args[1]
            issue = store["issues"][number]
            node = issue["node"]
            if (verb, rest) == ("PATCH", None):
                titles = {m["number"]: m["title"]
                          for m in store["milestones"]}
                title = titles[body["milestone"]]
                node["milestone"] = {"title": title}
                wrote(f"{number} milestone {title}")
            if (verb, rest) == ("POST", "/labels"):
                store["label"] = True
                node["labels"]["nodes"] += [
                    {"name": n} for n in body["labels"]]
                wrote(f"{number} on")
            if (verb, rest) == ("POST", "/comments"):
                issue["comments"].append(body["body"])
                wrote(f"{number} comment {body['body']}")
            if (verb, rest) == ("DELETE", f"/labels/{LABEL}"):
                if not has(node) or down == "gone":
                    sys.exit("gh: Label does not exist (HTTP 404)")
                node["labels"]["nodes"] = []
                wrote(f"{number} off")
        sys.exit(f"unknown gh call: {args}")
        """#
}
