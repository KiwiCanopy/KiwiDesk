"""Compile many mutations into one binary, each behind a switch.

`scripts/mutate --switched` builds a scratch copy of the tree in which
every function a mutation changes holds the mutated body beside the
original one:

    { if KiwiDeskMutant.on(3) { mutated } else { original } }

The test process picks one body by `$KIWIDESK_MUTANT` and notes in
`$KIWIDESK_MUTANT_REACHED` that it ran it. Whole bodies, because any
edit inside one then stays plain Swift: the two never share a scope or
an expression.

What cannot be switched is left to a rebuild: an edit outside a
function body, one that changes where a function starts or ends, and
one the compiler refuses beside the original. `drop` reads the last
kind from the build's own errors, so one bad mutation costs the others
nothing but a retry.

The positions come from the compiler's own parse. Its JSON form is not
read: for some closure types it closes the wrong bracket (Swift
6.4.2).
"""

import re
import subprocess

# The package's language mode; 5 refuses a bare /regex/.
PARSE = ["swiftc", "-frontend", "-dump-parse", "-swift-version", "6", "-"]
FUNCTIONS = {
    "func_decl",
    "accessor_decl",
    "constructor_decl",
    "destructor_decl",
}
NODE = re.compile(r"^( *)\((?:\w+=)?(\w+)(.*)")
RANGE = re.compile(
    r"range=\[<stdin>:(\d+):(\d+) - (?:line|<stdin>):(\d+):(\d+)\]"
)
ERROR = re.compile(r"^(/[^:\n]+\.swift):(\d+):\d+: .*?error:", re.MULTILINE)
COLOUR = re.compile(r"\x1b\[[\d;]*m")
# Appended to each switched file, private to it: a file of its own would
# have to be told apart in every module that sees another's internals.
SWITCH = """
import Darwin
private nonisolated enum KiwiDeskMutant {
    static let chosen = getenv("KIWIDESK_MUTANT").map { atoi($0) } ?? 0
    static let reached: Void = {
        guard let path = getenv("KIWIDESK_MUTANT_REACHED") else { return }
        let file = open(path, O_WRONLY | O_CREAT, 0o600)
        if file >= 0 { close(file) }
    }()
    static func on(_ number: Int32) -> Bool {
        guard number == chosen else { return false }
        _ = reached
        return true
    }
}
"""


class Body:
    """A function body: the bytes between its braces, and whether it is
    one expression, whose value Swift returns without a `return`."""

    def __init__(self, start, end):
        self.start, self.end, self.kinds = start, end, []

    def is_expression(self):
        return len(self.kinds) == 1 and self.kinds[0].endswith("_expr")


def bodies(text):
    """Every function body of a Swift file, or None if it does not
    parse. `text` is bytes, as the compiler's columns count them."""
    parse = subprocess.run(PARSE, input=text, capture_output=True)
    if parse.returncode != 0:
        return None
    starts = [0]
    for line in text.split(b"\n"):
        starts.append(starts[-1] + len(line) + 1)
    found, open_nodes = [], []
    for line in parse.stdout.decode(errors="replace").splitlines():
        node = NODE.match(line)
        if not node:
            continue
        depth, kind = len(node[1]), node[2]
        while open_nodes and open_nodes[-1][0] >= depth:
            open_nodes.pop()
        parent = open_nodes[-1] if open_nodes else (0, None, None)
        if parent[2]:
            parent[2].kinds.append(kind)
        body, place = None, RANGE.search(node[3])
        if kind == "brace_stmt" and parent[1] in FUNCTIONS and place:
            line1, column1, line2, column2 = map(int, place.groups())
            body = Body(
                starts[line1 - 1] + column1, starts[line2 - 1] + column2 - 1
            )
            # A macro's or a synthesized body has no braces of its own.
            if (
                text[body.start - 1 : body.start] == b"{"
                and text[body.end : body.end + 1] == b"}"
            ):
                found.append(body)
        open_nodes.append((depth, kind, body))
    return found


class Switched:
    """The mutations compiled into one copy of the tree. `left` says
    why each of the others needs a build of its own."""

    def __init__(self, root, spec):
        self.root, self.spec = root, spec
        self.rows, self.left, self.original = {}, {}, {}
        self.lines = {}
        parsed = {}
        for index, item in enumerate(spec):
            path = root / item["file"]
            if path.suffix != ".swift":
                self.left[index] = "no Swift source"
                continue
            if path not in parsed:
                self.original[path] = path.read_bytes()
                parsed[path] = bodies(self.original[path]) or []
            place = self.place(self.original[path], parsed[path], item)
            if isinstance(place, str):
                self.left[index] = place
            else:
                self.rows[index] = (path, *place)

    @staticmethod
    def place(text, found, item):
        """The body an edit lies in and that body mutated, or why
        there is none."""
        old, new = item["old"].encode(), item["new"].encode()
        at = text.index(old)
        around = [
            body
            for body in found
            if body.start <= at and at + len(old) <= body.end
        ]
        if not around:
            return "outside a function body"
        body = max(around, key=lambda body: body.start)
        mutated = text[:at] + new + text[at + len(old) :]
        end = body.end + len(new) - len(old)
        after = [
            other
            for other in bodies(mutated) or []
            if (other.start, other.end) == (body.start, end)
        ]
        if not after:
            return "it changes where a function ends"
        return body, after[0], at, old, new

    def write(self):
        """Puts the switched text in place of each mutated file."""
        self.lines = {}
        for path, text in self.original.items():
            rows = {
                index: row[1:]
                for index, row in self.rows.items()
                if row[0] == path
            }
            if rows:
                text = self.text(path, rows)
            # An untouched file keeps its time, so a retry is short.
            if path.read_bytes() != text:
                path.write_bytes(text)

    def text(self, path, rows):
        text, out, done = self.original[path], b"", 0
        # A function inside another that changes too: the outer one's.
        spans = {}
        for body, *_ in rows.values():
            spans[body.start, body.end] = body
        outer = [
            body
            for key, body in sorted(spans.items())
            if not any(
                other[0] < key[0] and key[1] < other[1] for other in spans
            )
        ]
        lines = self.lines.setdefault(path, [])
        for body in outer:
            out += text[done : body.start]
            first = out.count(b"\n") + 1
            branches = []
            for index, (own, after, at, old, new) in sorted(rows.items()):
                if not (body.start <= own.start and own.end <= body.end):
                    continue
                mutated = (
                    text[body.start : at]
                    + new
                    + text[at + len(old) : body.end]
                )
                single = (after if own is body else body).is_expression()
                branches.append((index, mutated, single))
            # Swift returns an expression without a `return` only where
            # every branch is one.
            mixed = {body.is_expression(), *(b[2] for b in branches)}
            told = b"return " if len(mixed) > 1 else b""
            for index, mutated, single in branches:
                # On lines of its own, so an error names one body.
                out += b" if KiwiDeskMutant.on(%d) {\n" % (index + 1)
                begins = out.count(b"\n") + 1
                out += (told if single else b"") + mutated
                lines.append((begins, out.count(b"\n") + 1, {index}))
                out += b"\n} else"
            out += b" {\n" + (told if body.is_expression() else b"")
            out += text[body.start : body.end] + b"} "
            whole = {index for index, *_ in branches}
            lines.append((first, out.count(b"\n") + 1, whole))
            done = body.end
        return out + text[done:] + SWITCH.encode()

    def restore(self):
        """The files as they were: a guard reads them as it runs."""
        for path, text in self.original.items():
            if path.read_bytes() != text:
                path.write_bytes(text)

    def drop(self, output):
        """Leaves out each mutation the build's errors lie in, or all
        where they name none. Says whether any is still switched."""
        blamed = set()
        for file, line in ERROR.findall(COLOUR.sub("", output)):
            spans = {
                path: found
                for path, found in self.lines.items()
                if path.samefile(file)
            }
            for path, found in spans.items():
                # The narrowest: a mutated body before its function.
                around = sorted(
                    (last - first, sorted(rows))
                    for first, last, rows in found
                    if first <= int(line) <= last
                )
                blamed.update(
                    around[0][1]
                    if around
                    else [i for i, row in self.rows.items() if row[0] == path]
                )
        blamed &= self.rows.keys()
        for index in blamed or set(self.rows):
            del self.rows[index]
            self.left[index] = "it does not compile beside the original"
        return bool(self.rows)
