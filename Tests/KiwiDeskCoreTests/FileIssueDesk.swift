import Foundation

/// `scripts/file-issue` against a fake `gh` that keeps one issue in
/// a file, so a filing runs whole and reaches no network (#4024).
/// The fake logs each call and refuses any it does not know.
struct FileIssueDesk {
    let root: URL
    private var bin: URL { root.appendingPathComponent("bin") }

    init() throws {
        root = testTemporaryDirectory.appendingPathComponent(
            "file-issue-\(UUID().uuidString)"
        )
        try FileManager.default.createDirectory(
            at: bin,
            withIntermediateDirectories: true
        )
        try Data("What happened\n".utf8).write(to: body)
        let gh = bin.appendingPathComponent("gh")
        try Data(Self.fake.utf8).write(to: gh)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: gh.path
        )
    }

    var body: URL { root.appendingPathComponent("body.md") }

    func remove() { try? FileManager.default.removeItem(at: root) }

    /// Runs the script from a folder that is no repository; `fault`
    /// names what the fake gets wrong, and "no-gh" takes it away.
    func file(
        _ arguments: [String],
        fault: String = ""
    ) throws -> ScriptRun {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "\(bin.path):\(env["PATH"] ?? "/usr/bin:/bin")"
        if fault == "no-gh" { env["PATH"] = "/usr/bin:/bin" }
        env["FAKE_ROOT"] = root.path
        env["FAKE_FAULT"] = fault
        // The hung call must be the test's only one: this short, a
        // loaded machine could time out any other.
        if fault.hasSuffix("-hang") {
            env["KIWIDESK_FILE_ISSUE_TIMEOUT"] = "2"
        }
        env["KIWIDESK_FILE_ISSUE_WAIT"] = "0"
        return try spawn(
            scriptFixtureRepoRoot()
                .appendingPathComponent("scripts/file-issue").path,
            arguments,
            environment: env,
            currentDirectory: root
        )
    }

    /// The folder every `gh` ran in, which names its repository.
    var repositories: Set<String> {
        let log = root.appendingPathComponent("folders")
        let text = try? String(contentsOf: log, encoding: .utf8)
        return Set((text ?? "").split(separator: "\n").map(String.init))
    }

    /// Each call in order: discover, milestones, create, patch,
    /// fields, read.
    var calls: [String] {
        let log = root.appendingPathComponent("calls")
        let text = try? String(contentsOf: log, encoding: .utf8)
        return (text ?? "").split(separator: "\n").map(String.init)
    }

    /// The issue as the fake holds it, its values by name.
    var issue: [String: String] {
        let file = root.appendingPathComponent("issue.json")
        guard let data = try? Data(contentsOf: file),
            let value = try? JSONSerialization.jsonObject(with: data)
        else { return [:] }
        return value as? [String: String] ?? [:]
    }

    /// Starts with issue 7 already filed and untriaged.
    func seedIssue(_ json: String = #"{"title": "old"}"#) throws {
        try Data(json.utf8)
            .write(to: root.appendingPathComponent("issue.json"))
    }

    private static let fake = #"""
        #!/usr/bin/env python3
        import json, os, re, sys, time
        root, fault = os.environ["FAKE_ROOT"], os.environ["FAKE_FAULT"]
        store = os.path.join(root, "issue.json")
        args = sys.argv[1:]

        def log(call):
            with open(os.path.join(root, "calls"), "a") as file:
                file.write(call + "\n")
            with open(os.path.join(root, "folders"), "a") as file:
                file.write(os.path.realpath(os.getcwd()) + "\n")
            if fault == call + "-down":
                sys.exit("HTTP 502")
            if fault == call + "-hang":
                time.sleep(600)
            if fault == call + "-html":
                print("<html>")
                sys.exit(0)
            if fault == call + "-list":
                answer([])

        def load():
            with open(store) as file:
                return json.load(file)

        def save(issue):
            with open(store, "w") as file:
                json.dump(issue, file)

        def answer(value):
            print(json.dumps(value))
            sys.exit(0)

        def field(key, names):
            options = [{"id": f"{key}-{n}", "name": n} for n in names]
            return {"id": key, "options": options}

        if args[0] != "api":
            sys.exit("unknown gh call")
        args = args[1:]
        path = "repos/{owner}/{repo}"
        if args[0] == "graphql" and "issueFields(first" in args[-1]:
            log("discover")
            if args[1:5] != ["-F", "owner={owner}", "-F", "name={repo}"]:
                sys.exit("no repository named")
            # GitHub wants the member type, and a field's own name
            # takes a scope the token may lack.
            shape = " ".join(args[-1].split())
            if "nodes { ... on IssueFieldSingleSelect { id " \
                    "options { id name } } }" not in shape:
                sys.exit("INSUFFICIENT_SCOPES or selectionMismatch")
            nodes = [
                {},
                field("EF", ["Low", "Medium", "High"]),
                field("PR", ["Urgent", "High", "Medium", "Low"]),
            ]
            if fault == "no-effort":
                del nodes[1]
            if fault == "two-efforts":
                nodes.append(field("E2", ["High", "Medium", "Low"]))
            repository = {"issueFields": {"nodes": nodes}}
            answer({"data": {"repository": repository}})
        if args == ["--paginate", "--slurp",
                    path + "/milestones?state=open&per_page=100"]:
            log("milestones")
            stones = [{"title": "6.5.0", "number": 69},
                      {"title": "7.0.0", "number": 70},
                      {"title": "Some day", "number": 72}]
            if fault == "ambiguous":
                stones.append({"title": "69", "number": 71})
            answer([[stone] for stone in stones])
        if args == ["-X", "POST", path + "/issues", "--input", "-"]:
            log("create")
            save(json.load(sys.stdin))
            answer({} if fault == "create-garbled"
                   else {"number": 7, "node_id": "I_7"})
        if args == ["-X", "PATCH", path + "/issues/7", "--input", "-"]:
            log("patch")
            issue, patch = load(), json.load(sys.stdin)
            if fault != "type-dropped":
                issue["type"] = patch["type"]
            if fault != "milestone-dropped":
                issue["milestone"] = str(patch["milestone"])
            save(issue)
            answer({})
        if args[0] == "graphql" and args[1:3] == ["-f", "id=I_7"]:
            log("fields")
            issue = load()
            if not args[-1].startswith(
                "query=mutation($id:ID!) { setIssueFieldValue("
                "input:{issueId:$id, issueFields:["
            ):
                sys.exit("no such mutation")
            pairs = re.findall(
                r'fieldId:"(\w+)", singleSelectOptionId:"(\w+)-(\w+)"',
                args[-1],
            )
            for key, owner, name in pairs:
                if key != owner:
                    sys.exit("option of another field")
                if fault != key + "-dropped":
                    issue[key] = name
            save(issue)
            answer({"errors": ["no"]} if fault == "refused" else {})
        if args == [path + "/issues/7"]:
            log("read")
            issue = load()
            if fault == "late-read":
                late = os.path.join(root, "late")
                if not os.path.exists(late):
                    open(late, "w").close()
                    issue = {}
            stone = issue.get("milestone", "None")
            reply = {
                "number": 8 if fault == "transferred" else 7,
                "node_id": "I_7",
                "type": {"name": issue["type"]}
                if "type" in issue else None,
                "milestone": None if stone == "None"
                else {"number": int(stone)},
                "issue_field_values": [
                    {"issue_field_name": label,
                     "single_select_option": {"name": issue[key]}}
                    for key, label in [("PR", "Priority"),
                                       ("EF", "Effort")]
                    if key in issue
                ],
            }
            if fault == "pull-request":
                reply["pull_request"] = {"url": "x"}
            answer(reply)
        sys.exit(f"unknown gh call: {args}")
        """#
}
