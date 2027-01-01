---
paths:
  - "Sources/KiwiDesk/AppDelegate*.swift"
  - "Sources/KiwiDesk/StatusItem*.swift"
  - "Sources/KiwiDesk/KiwiApplication*.swift"
  - "Sources/KiwiDesk/MainMenu*.swift"
  - "Sources/KiwiDesk/QuitSheets*.swift"
  - "Sources/KiwiDesk/PanelHandBack*.swift"
  - "Sources/KiwiDesk/DockPresentation*.swift"
  - "Sources/KiwiDesk/OtherWindowManagerAlert*.swift"
  - "Sources/KiwiDesk/SingleInstanceGuard*.swift"
  - "Sources/KiwiDesk/PermissionTransition*.swift"
  - "Sources/KiwiDesk/ConfigIssuesWindow*.swift"
  - "Sources/KiwiDesk/main.swift"
  - "Sources/KiwiDesk/Updates/**"
  - "Sources/KiwiDesk/Onboarding/**"
  - "Sources/KiwiDesk/BootNotice/**"
  - "Sources/KiwiDesk/NewScreenSetup/**"
  - "Sources/KiwiDesk/CuePlate/**"
  - "Sources/KiwiDesk/LookPicker/LookPicker*.swift"
  - "Sources/KiwiDesk/SpaceOverview/SpaceOverview*.swift"
  - "Sources/KiwiDesk/Jump/JumpPanel*.swift"
  - "Sources/KiwiDesk/Jump/JumpKey*.swift"
  - "Sources/KiwiDesk/Shortcuts/KeySequenceHint*.swift"
  - "Sources/KiwiDesk/Settings/SettingsWindowController*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Leave*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+SaveAction*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Root*.swift"
  - "Sources/KiwiDesk/Settings/SimpleScreen*.swift"
  - "Sources/KiwiDesk/Settings/Support/**"
---

# GUI: the app's windows, their raise, close and quit

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## No window controller changes the activation policy

A content window comes forward with `NSApp.forceFront`, which
shows and activates it from `.accessory`. Never
`setActivationPolicy` from a controller, and never a helper that
wraps one.

`ActivationPolicySeamTests` holds the line and **its `allowed` map
is the one copy of who may** — today launch and the
single-instance alert, each for a reason stated there. The
argument, and why the rule is phrased as an obligation on
controllers rather than as a claim about the process, is
"Permanent accessory mode" in `docs/design-decisions.md`.

## A key window without `.closable` answers Close itself (#1533)

The hidden main menu carries the standard File ▸ Close on ⌘W
with no target, so the key window answers it. A NON-ACTIVATING
key panel — the key panel (#1875, #2246) — hands its key
equivalents to that menu itself, since KiwiDesk's menu is not the
one in the menu bar while the panel is up
(`PanelHandBackTests` ▸ `chordsReachTheMainMenu`). **A
non-activating key panel hands its chords only through
`MainMenu.performPanelChord`, and a row joins the File or Edit
menu only once it is ruled safe to fire while another app is in
front** — the user believes that app has the keyboard, so a ⌘Q
aimed at it must never quit KiwiDesk (owner ruling 2026-10-13,
`PanelChordTests` ▸ `onlyRuledActions`, `PanelChordTests` ▸
`noWholeMenuForward`). **While key, such a panel claims its own
⌘ chords before any menu, hands only the File and Edit chords on,
and swallows any other chord a KiwiDesk menu holds**
(`JumpPanelEventTests` ▸ `appMenuChordsAreSwallowed`,
`JumpPanelEventTests` ▸ `panelChordsLeaveEditAlone`). On KiwiHub's
Windows and Spaces sides and in the Space overview, claim ⌘Q, ⌘H,
⌘W and ⌘M through `JumpAct.of`, by the typed letter and never the key code (#3951,
`JumpActKeyTests` ▸ `typedLetter`). AppKit's own
validation greys that item for a window whose style mask lacks
`.closable` (measured: a borderless `NSPanel` fails
`validateUserInterfaceItem` for `performClose(_:)`), so a
key-capable window built without it must validate and perform
the item itself, routing to the close its keyboard already has,
or ⌘W beeps at it while closing everything else. Follow
`JumpPanel`, whose item and verdict `MainMenuTests` holds;
`UpdatePopupPanel` owes the same (`UpdatePopupClosingTests` ▸
`closeVerdict`). Adding `.closable` instead is the wrong door: it
routes through AppKit's `close()` and past the panel's own close,
which runs the exit fade.

A keyboard panel is keyed through `PanelHandBack.present` and
never activates KiwiDesk: an activation raises the Settings
window and re-reports it focused (#1875, `PanelHandBackTests` ▸
`panelsPresentThroughTheDoor`, `panelsAreNonActivating`).

## Unsaved edits ask at the window; a quit closes every dialog (#2049)

**A quit, restart or logout closes every sheet as Cancel, through
the one `QuitSheets.clearOwnWindows()`** — `KiwiApplication`'s
`terminate(_:)` and the power-off observer call it, and a new
quit path calls that door rather than `NSApp.terminate` around
it; while the unsaved-edits question is up the door brings it
forward and closes nothing. **Unsaved Settings edits are asked
about only through `SettingsModel.leavingDraft`**, from the
window's `windowShouldClose` and from `applicationShouldTerminate`
while Settings is open — which CANCELS the quit and lets the
answer quit again, never `.terminateLater`, whose modal-panel run
loop mode deafens the AX observers (accessibility-observers.md) — and never
by a dialog of its own; **a logout, restart or shut down is
never asked about** — macOS asks a menu-bar app only past its
point of no return — so the power-off notice and
`QuitReason.isPowerOff` drop the draft first (#2135,
`PowerOffQuitTests`). **Any sheet a leave waits on settles the
leave on its own dismissal**, not only from its buttons: a quit
ending the sheet or a rebuild tearing its host down would
otherwise orphan the leave, which then holds every later quit. Its
Save is the model's one primary Save (`performPrimarySave`,
`primarySaveEnabled`, `primarySaveLabel`), never a copy beside it.
`windowWillClose` owns "no draft outlives the window" and a fresh
open's reload is the backstop; a SIGTERM drops the draft and
quits unasked. `QuitSheetsTests` and `DraftLeaveTests` hold the
verdicts and `QuitSheetsWiringTests` the paths; the argument is
*Unsaved edits ask at the window; a quit closes every dialog* in
`docs/design-decisions.md`.

## The Settings raise tells Core first (#1281)

**The marked own window's raise goes through
`KiwiCore.focusOwnWindow(number:)` before `NSApp.forceFront`.**
A bare order-front of a window the row just panned out reports a
clickless focus, and inside `PlacementLedger.echoWindow` of that
pan it is the exact shape #1161's placement distrust bounces —
the menu click "did nothing" while the focus verbs, which set
state focus first, worked. The Space gate and the window-number
bridge are Core's, kept beside the arm they mirror
(`KiwiCore+PlacementBounce.swift`, `EventLoop.ownWindowID`), so
this tree never spells the focus VERB or a copy of either;
`SettingsOpenFocusSeamTests` pins the branch ORDER and carries
the `allowed` map of who may call the door, which is the one
copy, and `PlacementIntentTests` holds what the door does. The
call is made for a CLOSED window too: re-shown, an `NSWindow`
keeps its number, so the door is handed a number Core no longer
tracks and answers it rather than refusing — the return takes
the focus in the fold (#1414; #1380's debt retired with that
rule), and state-and-layout-away.md owns where; this tree only makes
the call, and never skips it because the window looks untracked,
which it cannot tell anyway. The
argument is *An own act is never a bounce* under "A placement
bounce is the app's answer, not the user's (#1161)" in
`docs/design-decisions.md`.

**A raise Core starts takes the other order of the same two
halves (#1869).** Hover focus issues the focus command itself and
then hands the GUI only the window number, through
`PointerRest.frontOwnWindow`, which `AppDelegate` wires to
`forceFront` with no door call — the command already made the
report intended, and only once it moved the focus does Core ask
for the front (`HoverFocusOwnWindowTests`,
`HoverFocusWiringTests` ▸ `frontOwnWindowIsWired`). The hook is
hover's: a second Core-started raise of the marked window first
moves it beside `EventLoop.ownWindow(number:)`, rather than reaching
into the pointer rest.

## A window that finishes something already begun comes forward

**It activates at the moment it appears, a window a framework
opened included — and it refuses any affordance that parks it out
of that activation's reach.** `.accessory` earns no Dock tile, so
`requestUserAttention` and every other Dock-borne nudge is inert
here, and activating a process deminiaturizes nothing. The
corollary under "Permanent accessory mode" in
`docs/design-decisions.md` argues why, and scopes it — an
unsolicited OFFER never takes the screen, which is
[gui-updates.md](gui-updates.md) ▸ *An update waits where the
user can find it*.

Take the seam that NAMES the moment the window appears; a
callback that merely fires near it is a race, not a fix. #1011 is
the worked case (Sparkle 2.11.0, the version `Package.resolved`
pins — a bump re-checks it): `UpdatePromptDriver` overrides
`showReady(toInstallAndRelaunch:)`, and `UpdatePromptPolicy` refuses
the status window's minimize button. That holds for Sparkle's own
prompt. **Never bring KiwiDesk's own update window forward because
an update became ready** (#4305): its button takes Return, which
someone typing elsewhere would press, so out of sight it sets the
mark instead (`UpdateOutOfSightTests`).

**A guard on such an override pins the WIRING beside the body**
— `UpdatePromptWiringTests` holds that the framework is shown
through that driver and not a stock one, because an override
left in place and no longer reached is how the defect returns
with every count still at one. It is a suite of its own for
that reason: `UpdatePromptFocusTests` reads what the override
DECLARES and structurally cannot see what it is wired to.

## Window management starts through one door (#2050)

**Every path that starts window management calls
`AppDelegate.startManaging()`, which refuses unless `coreHold`
reads `.running` — the permission granted AND Start Tiling
pressed, as `TilingConsent` records it.** A grant alone is not a
request to tile; a new start path (a resume row, a restart)
spelling `core.start()` itself would tile a first run without
asking. A surface's hold state — why management is not
running — is written only from `syncCoreHold()`, which derives
the one `CoreHold` reading. `StartTilingWiringTests` holds the door's
guard, `core.start()` spelled nowhere else and the one sync
writing every surface; the argument is
`docs/design-decisions.md` ▸ Granting Accessibility is not a
request to tile.

**Granted means full access** (#3930). macOS 27.3 can allow some
apps only: treat `.someApps` as no permission
(`AccessibilityAccessWiringTests` ▸ `transitions`), and switch
words about the grant on `GrantRoute.of(_:offersPerApp:)`
(`GrantRouteTests`); `offersPerApp` alone decides only between
opening the pane and showing the steps. Reading the grant is
[core-boundaries.md](core-boundaries.md)'s; the argument is
`docs/design-decisions.md` ▸ Access to some apps counts as no
access.

## A tour page leads on through one button (#3963)

**A first-launch tour page turns through `OnboardingContinueButton`
alone**, whose one press record refuses the rest of a double click
and a held Return (`ContinuedPressTests` ▸ `oneButton`).

## A window that must clear the bars derives its level

The bars render at `BarPanel.level`. **A window that must not be
covered by one takes `BarPanel.aboveLevel` rather than writing
`.floating` — or `.floating` plus a step — again at the raising
site.** The two spellings are one fact ("the bars are here, and
this is above them"), and written apart they drift the day the
bars move. The first-launch tour is what asked for the constant
(#828), and it takes it only once the grant lands: raised
earlier it would sit over the System Settings window the grant
step sends the user to.

Not every overlay wants that step, and the ones that do not are
deliberate: some of the app's own panels are the bars' PEERS and
settle with them in raise order. Which they are, and why each
stays a peer, is `BarPanel.level`'s own doc comment — the
authority for this rule, and the one place that list lives.
