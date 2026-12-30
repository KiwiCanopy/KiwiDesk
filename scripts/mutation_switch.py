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
function body, one that changes where a function starts or ends, one
the compiler refuses beside the original, and one in a function
returning `some ...`. There a second body changes the hidden type, and
an incremental build does not recompile a caller in another file: the
test process then crashes (#4152). `drop` reads what the compiler
refuses from the build's own errors, so one bad mutation costs the
others nothing but a retry.

Not seen: a test that starts the built program with an environment of
its own runs the original code there. `--rebuild` is the answer to a
switched verdict in doubt.

The positions come from the compiler's own parse. Its JSON form is not
read: for some closure types it closes the wrong bracket (Swift
6.4.2).
"""

import re
import subprocess
from pathlib import Path

# The package's language mode; 5 refuses a bare /regex/.
FRONTEND = ["swiftc", "-frontend", "-swift-version", "6"]
FUNCTIONS = {
    "func_decl",
    "accessor_decl",
    "constructor_decl",
    "destructor_decl",
}
RETURNING = {"func_decl", "subscript_decl"}
OWNERS = RETURNING | {"var_decl", "constructor_decl", "destructor_decl"}
NODE = re.compile(r"^( *)\((?:\w+=)?(\w+)(.*)")
GETTER = re.compile(r" get for=")
RANGE = re.compile(
    r"range=\[<stdin>:(\d+):(\d+) - (?:line|<stdin>):(\d+):(\d+)\]"
)
ERROR = re.compile(r"^(/[^:\n]+\.swift):(\d+):\d+: .*?error:", re.MULTILINE)
COLOUR = re.compile(r"\x1b\[[\d;]*m")
VARIABLES = ("KIWIDESK_MUTANT", "KIWIDESK_MUTANT_REACHED")
# Appended to each switched file, private to it: a file of its own would
# have to be told apart in every module that sees another's internals.
SUPPORT = """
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
    """A function body: the bytes between its braces, and whether the
    function has a result, and one of a hidden type (`some`)."""

    def __init__(self, start, end, returns, opaque):
        self.start, self.end = start, end
        self.returns, self.opaque = returns, opaque
        self.kinds = []

    def is_result(self, text):
        """Whether it is one expression, whose value Swift returns
        without a `return`. The parse leaves out what `#if` holds, and
        a `return` before that would end the function there."""
        return (
            self.returns
            and len(self.kinds) == 1
            and self.kinds[0].endswith("_expr")
            and b"#if" not in text
        )


def bodies(text):
    """Every function body of a Swift file, or None if it does not
    parse. `text` is bytes, as the compiler's columns count them."""
    parse = subprocess.run(
        [*FRONTEND, "-dump-parse", "-"], input=text, capture_output=True
    )
    if parse.returncode != 0:
        return None
    starts = [0]
    for line in text.split(b"\n"):
        starts.append(starts[-1] + len(line) + 1)
    found, open_nodes, opaque_at, returns_at = [], [], {}, {}
    for line in parse.stdout.decode(errors="replace").splitlines():
        node = NODE.match(line)
        if not node:
            continue
        depth, kind = len(node[1]), node[2]
        while open_nodes and open_nodes[-1][0] >= depth:
            open_nodes.pop()
        parent = open_nodes[-1] if open_nodes else (-1, None, None)
        if kind in FUNCTIONS:
            returns_at[depth] = bool(GETTER.search(node[3]))
        elif "(result=" in line:
            returns_at[parent[0]] = True
        # A property's type is a node of its own, before the property.
        if kind == "pattern_binding_decl" or kind in RETURNING:
            opaque_at[depth] = False
        if "type_opaque_return" in line:
            owner = [
                at
                for at, name, _ in [*open_nodes, (depth, kind, None)]
                if name == "pattern_binding_decl" or name in RETURNING
            ]
            if owner:
                opaque_at[owner[-1]] = True
        if parent[2]:
            parent[2].kinds.append(kind)
        body, place = None, RANGE.search(node[3])
        if kind == "brace_stmt" and parent[1] in FUNCTIONS and place:
            line1, column1, line2, column2 = map(int, place.groups())
            owner = [at for at, name, _ in open_nodes if name in OWNERS][-1]
            returns = returns_at.get(parent[0], False)
            body = Body(
                starts[line1 - 1] + column1,
                starts[line2 - 1] + column2 - 1,
                returns,
                opaque_at.get(owner, False),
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
        if any(outer.opaque for outer in around):
            return "in a function returning `some`"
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
                shape = after if own is body else body
                branches.append((index, mutated, shape.is_result(mutated)))
            original = text[body.start : body.end]
            alone = body.is_result(original)
            # Swift returns an expression without a `return` only where
            # every branch is one.
            mixed = {alone, *(branch[2] for branch in branches)}
            told = b"return " if len(mixed) > 1 else b""
            for index, mutated, single in branches:
                # On lines of its own, so an error names one body.
                out += b" if KiwiDeskMutant.on(%d) {\n" % (index + 1)
                begins = out.count(b"\n") + 1
                out += (told if single else b"") + mutated
                lines.append((begins, out.count(b"\n") + 1, {index}))
                out += b"\n} else"
            out += b" {\n" + (told if alone else b"") + original + b"} "
            whole = {index for index, *_ in branches}
            lines.append((first, out.count(b"\n") + 1, whole))
            done = body.end
        return out + text[done:] + SUPPORT.encode()

    def environment(self, index=None):
        """What turns one mutation on, or none. No row has number 0,
        yet a test that minds the variables sees them."""
        number = 0 if index is None else index + 1
        return dict(zip(VARIABLES, (str(number), str(self.mark(number)))))

    def ran(self, index):
        """Whether a run with this mutation on reached its body."""
        return self.mark(index + 1).exists()

    def mark(self, number):
        return self.root.parent / f"reached-{number}"

    def restore(self):
        """The files as they were: a guard reads them as it runs."""
        for path, text in self.original.items():
            if path.read_bytes() != text:
                path.write_bytes(text)

    def drop(self, output):
        """Leaves out each mutation the build's errors lie in, or all
        where they name none."""
        blamed = set()
        for file, line in ERROR.findall(COLOUR.sub("", output)):
            # The narrowest: a mutated body before its function.
            around = sorted(
                (last - first, sorted(rows))
                for first, last, rows in self.lines.get(
                    Path(file).resolve(), []
                )
                if first <= int(line) <= last
            )
            blamed.update(around[0][1] if around else [])
        blamed &= self.rows.keys()
        why = "it does not compile beside the original"
        if not blamed:
            why = "the build with the switches failed and named no mutation"
        for index in blamed or set(self.rows):
            self.leave(index, why)

    def leave(self, index, why):
        """Gives a mutation up to a build of its own."""
        del self.rows[index]
        self.left[index] = why
