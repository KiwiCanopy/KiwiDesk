---
paths:
  - "scripts/build-app.sh"
  - ".github/workflows/release.yml"
---

# Packaging: notarization, one ticket per artifact

Part of [packaging-and-release.md](packaging-and-release.md),
which holds the family's shared rules and its index.

## Every distributable artifact needs its OWN ticket

And this cannot be caught on the machine that built it. A disk
image is a separate piece of signed code from the app inside it:
notarizing the app does not cover the `.dmg` carrying it, so
`--notarize --dmg` submits **twice** and staples each.

Like the `Bundle.module` trap in
[packaging-and-release.md](packaging-and-release.md), the build
machine is the one place the failure is invisible — a
locally-built image carries no `com.apple.quarantine` attribute,
so it mounts and runs perfectly here and only says "KiwiDesk is
damaged and can't be opened" after a real download.

**`spctl` is not the check.** `spctl --assess` is satisfied by an
*online* notarization lookup, so it answers `accepted` for an
artifact that was notarized but never stapled — which then fails
on a machine that is offline or behind a captive portal. Only
`xcrun stapler validate` proves the ticket is physically
attached.

**Verify by stamping quarantine on a copy:**

```bash
xattr -w com.apple.quarantine "0081;0;Safari;$(uuidgen)" <artifact>
```

Mount it, then `stapler validate` plus `spctl -a -vvv -t open
--context context:primary-signature` on the image and `-t exec`
on the app inside (image and app need different `spctl`
invocations).

Companion rule: **an archive meant for distribution is created
AFTER stapling, never reused from the notarization payload** —
the zip submitted to Apple is made pre-staple by construction, so
shipping it would strand every user with an unticketed bundle.
Applies to any artifact type added later (`.pkg`, the cask's
`.zip`, a Sparkle delta). `--zip` is the cask's archive and obeys
it: built after step 6, and refusing an unstapled bundle the way
`--dmg` does.

**An archive is the one artifact that carries no ticket of its
own, and that is not a loophole in the rule above.** A disk image
is signed code, so Apple can ticket it; a `.zip` is a container
with nowhere to put a signature, so `stapler` has no target to
staple to. The ticket therefore rides on the `.app` **inside** —
which is exactly why the archive must be built after the staple
rather than before it, and why a `--zip` run that cannot find a
stapled bundle names its output `-unnotarized.zip` instead of
producing something an upload would reach for.

**Attach every artifact the release builds (#968).**
`release.yml` asks `build-app.sh` for both — the archive the
cask installs and Sparkle downloads, and the disk image a
promoted download points at — and an artifact built and not
attached is invisible: the run is green, the notarization
succeeded, and the draft simply lacks a download nobody misses
until a link points at it. `ReleaseArtifactWorkflowTests`
reads the list off the build step's own argument array rather
than restating it, and holds each flag it finds to four things:
a step locates it, the draft step is handed that step's path,
the upload set carries it, and the superseded-asset cleanup
routes it. That last one is not a nicety — every artifact
carries the `-unnotarized` rename, so one attached and not
cleaned up leaves a draft offering both names — and which of the
two a person reaches for is not something to find out. **Read the
consuming side's rename once**, per artifact rather than per
copy: the workflow's `sibling_of` is that one reading, and the
per-artifact `case` block it replaced was already the second.
