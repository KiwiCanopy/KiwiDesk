"""What a mutation's proof has to build (#4492).

`scripts/mutate` asks two questions here, and every unknown answers
with the wider build:

`product(filter)` names the one test target a filter can match, for
`--test-product`.

`reads_only(file, tests)` says the tests that ran cannot run the
mutated code, so the binary built from HEAD gives the verdict a
rebuilt one would. Whether a test reads source text proves nothing: one
comparing that text with compiled code reds without a rebuild and
stays green with one. So the answer comes from the build itself. The
walk starts at the object files of the tests that ran and follows
each symbol to the test file defining it; it answers yes only where
no file it reaches imports a module of this package, or is the
mutated file.

Not seen: a test that starts the built app, or reads the build
folder by path.
"""

import json
import re
import subprocess
from pathlib import Path

# A file outside these is no input of the build.
BUILD_INPUTS = ("Sources/", "Tests/", "Vendor/", "Package.")
OBJECTS = (
    ".build/out/Intermediates.noindex/*.build/Debug/"
    "{target}-*.build/Objects-normal/*/*.o"
)
DECLARED = re.compile(
    r"\b(?:struct|class|enum|actor|extension|func)\s+([^\s(:{<]+)"
)


class Scope:
    def __init__(self, root):
        self.root = root
        self.sources, self.names, self.links = {}, {}, {}
        for path in sorted((root / "Tests").rglob("*.swift")):
            target = path.relative_to(root / "Tests").parts[0]
            self.sources.setdefault(target, {})[path.stem] = path
        modules = [
            re.escape(path.name)
            for folder in ("Sources", "Vendor")
            if (root / folder).is_dir()
            for path in (root / folder).iterdir()
        ]
        self.imports = re.compile(
            rf"\bimport\b.*\b({'|'.join(modules)})\b" if modules else ""
        )

    def product(self, test_filter):
        """The one test target the filter can match, or None. A match
        spells its literal words in a test's identifier, so a target
        declaring none of them has no match."""
        plain = re.sub(r"\\.", " ", test_filter)
        words = re.findall(r"\w{3,}", plain)
        if not words or "(?" in test_filter:
            return None
        able = [
            target
            for target in self.sources
            if any(word in self.vocabulary(target) for word in words)
        ]
        return able[0] if len(able) == 1 else None

    def vocabulary(self, target):
        if target not in self.names:
            names = [target]
            for stem, path in self.sources[target].items():
                names += [stem + ".swift"]
                names += DECLARED.findall(path.read_text())
            self.names[target] = "\n".join(names)
        return self.names[target]

    def reads_only(self, file, tests):
        if not file.startswith(BUILD_INPUTS):
            return True
        if not tests:
            return False
        reached = set()
        for target in {target for target, _ in tests}:
            links = self.object_links(target)
            todo = [stem for owner, stem in tests if owner == target]
            seen = set()
            while todo:
                stem = todo.pop()
                if stem in seen:
                    continue
                seen.add(stem)
                source = self.sources.get(target, {}).get(stem)
                if source is None or stem not in links:
                    return False
                if self.imports.search(source.read_text()):
                    return False
                reached.add(source)
                todo += links[stem]
        return self.root / file not in reached

    def object_links(self, target):
        """Each test file with the test files whose symbols it uses."""
        if target not in self.links:
            defines, uses = {}, {}
            objects = sorted(self.root.glob(OBJECTS.format(target=target)))
            for at in range(0, len(objects), 400):
                listing = subprocess.run(
                    ["nm", "-A", "-g", *map(str, objects[at : at + 400])],
                    capture_output=True,
                    text=True,
                ).stdout
                for line in listing.splitlines():
                    path, _, entry = line.partition(".o: ")
                    kind, _, symbol = entry.strip().rpartition(" ")
                    stem = path.rpartition("/")[2]
                    if kind.endswith("U"):
                        uses.setdefault(stem, set()).add(symbol)
                    else:
                        defines.setdefault(symbol, set()).add(stem)
            self.links[target] = {
                path.stem: {
                    owner
                    for symbol in uses.get(path.stem, ())
                    for owner in defines.get(symbol, ())
                }
                for path in objects
            }
        return self.links[target]


def tests_run(events):
    """The (target, file) of each test in an event stream file; empty
    where the stream is missing or does not say."""
    found = set()
    try:
        for line in Path(events).read_text().splitlines():
            record = json.loads(line)
            if record["kind"] != "test":
                continue
            where = record["payload"]["sourceLocation"]["fileID"]
            target, _, name = where.partition("/")
            found.add((target, name.removesuffix(".swift")))
    except (OSError, ValueError, KeyError, TypeError):
        return set()
    return found
