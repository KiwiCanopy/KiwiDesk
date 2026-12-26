/// The `gh` the issue desk's scripts meet. It answers the script's
/// own queries and calls and refuses every other, checks that the
/// list query passes its filters and pages on, and creates a missing
/// label when one is added, as GitHub does. It filters by state and
/// label but not by `since`, which goes by the last update.
extension IssueStateDesk {
    static let fake = #"""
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
        query = " ".join(args[-1].split())

        def noded(issue):
            # The close GitHub names is the one the query asks for.
            asked = re.search(
                r"timelineItems\((first|last):1, "
                r"itemTypes:\[CLOSED_EVENT\]\)", query)
            at = 0 if asked and asked[1] == "first" else -1
            return dict(issue["node"], timelineItems={
                "nodes": [issue["events"][at]]})

        nodes = {k: noded(v) for k, v in store["issues"].items()}
        if args[0] == "graphql":
            if args[1:5] != ["-F", "owner={owner}", "-F", "name={repo}"]:
                sys.exit("no repository named")
            given = dict(a.split("=", 1) for a in args[5:] if "=" in a)
            if "number" in given:
                answer({"data": {"repository": dict(
                    home, issue=nodes[given["number"]])}})
            if "--paginate" not in args or "--slurp" not in args:
                sys.exit("one page only")
            # A variable the query leaves unused filters nothing.
            if ("issues(first:100, after:$endCursor, states:$states, "
                    "labels:$labels, filterBy:{since:$since}) { "
                    "pageInfo { hasNextPage endCursor }") not in query:
                sys.exit("the filters or the paging went unasked")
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
