---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+LookDrawing.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookWallpaper*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookOwnWallpaper.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WallpaperCleanup.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookFileCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookSharedCommand.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookWallpaperCommand.swift"
  - "Sources/KiwiDeskCore/Profiles/LookReference.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+Look*.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+ProfileLook.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/Appearance/LookDocument.swift"
  - "Sources/KiwiDeskCore/Appearance/LookStore.swift"
---

# Profiles: the look library

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## The look library, its files and the gallery

**The look library is the palette library's twin (#1684) and owes
the same answers.** A breaking `ShelfLook` or `LookDocument`
change bumps `LookDocument.currentFormat` for `looks.json` AND
`SetupBundle.currentFormat`, which carries `[ShelfLook]` inline,
and rules the `LookExport` sidecar deliberately, as the palette
sidecar in [profiles-files.md](profiles-files.md) was. Since
#1740 that file states its `format`
(`LookDocument.currentFormat` when written) and carries its credit
beside the body: `LookStore.importLook(data:)` is its one reader,
refusing a newer file and crossing an older one in memory through
`ConfigMigration.lookExportSteps`, since the file is never
rewritten — so a `LookDocument.currentFormat` bump owes an entry
there lifting to the new format (`LookExportStepsCensusTests`), and
moves the site's copy with it (`site-build-reads.md` ▸ *The
gallery's look format*). An
older build that saves the library drops each look's `author`,
`based_on` and `gallery_id`, which its decoder does not know:
accepted, since a
bump would make that build read the whole library as unreadable.
A look has a fourth home since #1740: the origin a pick records,
a whole `ShelfLook` in the settings (`TilingSettings.lookOrigin`,
`look_origin`) and in the shared look (`LookBody.origin`), so a
breaking `ShelfLook` change reaches profiles and `gui.json` too,
and an older build's save drops it, the same accepted trade. The
worn look's picture rides beside it, never in it (#3478):
`TilingSettings.lookWallpaper` (`look_wallpaper`) and
`LookBody.wallpaper`, never a `LookKeys` path, so it never changes
whether a look reads applied (`LookWallpaperWearTests` ▸
`appliedIgnoresIt`). A new place that names a picture in the config
folder's `wallpapers/` joins the one `namedWallpapers()` walk, or
cleanup trashes a picture something still wears; nothing scans for
a home left out, so that is review's. A picture worn with no saved
look naming it — the look picker's own-wallpaper wear (#3977) and the
tour's wallpaper button (#4115) — is
kept by the screens the sweep also reads (`shownWallpapers()`,
never the `namedWallpapers()` walk, which a Remove trashes past), and
by its grace from the last press, which `lookWithOwnWallpaper`
restarts because a hash-named file is never rewritten, so a new such
door draws through it; a door that clears or replaces the live
`lookWallpaper` leaves its old picture to the sweep and never
trashes it eagerly, since another Desktop may still show it
(`OwnWallpaperWearTests`). A surface that says a look's wallpaper is
on asks `showsOwnWallpaper`, never the record alone, which outlives a
change in System Settings (#4125); the tour says it only after a
press in the same run and while `showsLiveWallpaper` held when the looks
step last read it: on a landing, a Revert, on appearing and
when a window becomes key. A picture KiwiDesk drew is
told apart by its stored mark alone (`LookWallpaper.drawn`, #3925):
a path that draws or extends one matches that case, never a user's
picture (`LookDrawingConnectTests`). A drawing is drawn in the
colours of the shipped look its mark names, whichever look holds it,
an edited copy or an own look included, and draws nothing where no
shipped look has that name; never in the holder's or the live colours
(owner, 2026-12-18, #4048, `UseCurrentDrawingTests` ▸
`editedCopyTakesTheShippedColours`, `UseCurrentDrawingTests` ▸
`unknownMarkDrawsNothing`). The mark stores a shipped
look's name, so renaming a shipped look owes a `ConfigMigration`
step reaching it in every home of the wallpaper, or its copies stop
drawing in silence. A binding whose `lua` is exactly
`look.apply("…")`, or that call with `keep_colors` after the name
(#4368), stores one too, and a saved look may already hold a
name that becomes bundled, by a rename or a new look: it takes a free
one, and its shortcuts follow (`LookNamesMigrationTests`, #3927). Read a screen's picture through
`KiwiCore.wallpaperName(_:on:)`, and hand its `DisplayID` form an
`asWorn(_:)` value, never the stored one: a drawing's keys are
slots, and a user's pictures are numbered for the screen count they
were stored at (#3954, `LookWallpaperNumberTests`). That count is the
highest number held, so a writer that may drop the last entry keeps it
through `LookWallpaper.filled(_:upTo:)`. A Settings tile alone shows
entry 1, as a thumbnail that says nothing about a screen. A
user's pick goes through `ShelfLook.pick`, never `apply` beside
it, or the credit Share and Save read goes stale
(`LookOriginTests`, `LookOriginSaveTests`); a new pick door is
review's, since nothing scans for one.
**A look's `gallery_id` is this Mac's record of a gallery
install (#1740)**: `KiwiCore.installGalleryLook` is its one
setter, every other door that brings a look in reads files
through `LookStore.importLook(data:)`, whose `LookExport.credited`
drops one, and an exported file leaves it behind (`uncredited`),
so a forged id never reaches Share's `based_on`
(`LookLinkInstallTests`). A new door that brings a look in takes
that reader or clears the id itself.
**And a look stores setting PATHS
and their wire spellings as data** (`LookKeys`): renaming a key
or value a look carries — any path in `LookKeys.all`, since
#1752 any colour path in `ColorPaletteKeys.all`, and a field
inside a stored value such as `gap.global`'s `{outer, inner}`
(#1739) — owes the `ConfigMigration` crossing a stored value
owes (§5), reaching every home of a stored look named above — since
`ShelfLook.apply` and `ShelfLook.admitted` skip a path they do
not know, an unmigrated rename drops the user's styling
silently. `LookKeysCensusTests` reds the rename — the motion paths
through its frozen wire list (`LookKeysCensusTests` ▸
`motionWirePathsAreFrozen`), since `LookKeys.motion` is derived
from `AnimationSettings`' keys; the migration crossing is review's.
**The KiwiDesk-Looks gallery refuses a look file its own
`schema/keys.json` does not describe** (KiwiDesk-Looks#27). Its
sync merges `kiwidesk look-schema` into that file on each
published release (#3892), so a new path, case or wider range
needs nothing here. A change the sync cannot make moves that
repository in step before the release ships: the look format, the
exported file's keys, and a path, case or Automatic colour that
leaves, which owes a retirement there (`retired_style`, a
`lookcheck.py` format gate) (`LookGalleryContractTests`). The sync
reports a narrowed range or a gone case on its pull request, which
review reads.
**A stored `AnimationSettings` field joins every look and the
shared look by that derivation (#2176)**, so adding one is a look
change too, and a shared look missing it owes
`settleSharedMotion` its value; **a bundled look, the tour's paint
and its Revert carry `LookKeys.styling` alone**, never motion
(`LookMotionTests`, `LookCatalogSeamTests` ▸ `glassReadsTheStarter`).
**A further input to the bundled looks joins
`BundledLooksMemo`'s key**, which holds their answer per screen
sizes (#2993, `BundledLooksMemoTests`), and a file newly under the
catalog joins `LookCatalogSeamTests` ▸ `catalogReadsNoHost`.
