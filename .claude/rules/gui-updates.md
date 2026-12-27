---
paths:
  - "Sources/KiwiDesk/AppDelegate*.swift"
  - "Sources/KiwiDesk/StatusItem*.swift"
  - "Sources/KiwiDesk/Updates/**"
  - "Sources/KiwiDesk/Settings/SettingsWindowController*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Navigate*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Root*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+WhatsNewTrail*.swift"
  - "Sources/KiwiDesk/Settings/WhatsNewTrailBanner*.swift"
  - "Sources/KiwiDesk/Settings/SettingsView+Reveal*.swift"
  - "Sources/KiwiDesk/Settings/SimpleScreen*.swift"
  - "Sources/KiwiDesk/Settings/Home/**"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+UpdateCommands.swift"
  - "Sources/KiwiDeskCore/Service/ServiceManager*.swift"
---

# GUI: updates, the icon's marks and What's new

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## An update waits where the user can find it

An unsolicited offer never takes the screen, the opposite of
[gui-windows.md](gui-windows.md) ▸ *A window that finishes
something already begun comes forward*, which also holds #1011 and
keeps a ready update window from coming forward. The guards
(#1013): a SCHEDULED update is never Sparkle's to show, whatever focus it
proposes — `UpdatePromptPolicy` declares gentle reminders and answers
`false` (`UpdateReminderPolicyTests`, which also resolves every
reminder selector through the ObjC runtime, since a near-miss on
an optional requirement compiles and silently stops conforming;
a Sparkle bump re-reads it beside #1011). The pending fact has
ONE home, the policy's `updatePending`: a consumer READS it at
render and never stores a copy, which a nudge could keep in sync
right up to the day it does not (`UpdateReminderTests` ▸ the
read-not-stored scan). The mark is a coloured NON-template
composite — the owner ruled orange — whose handler resolves the
bar's label colour at draw time; it is composited in `render()`
alone, AFTER the states that outrank an offer — a permission
warning, the starting phase, a config error, never the
not-started idle, whose dimmed icon carries it (#2050,
`StartTilingGateTests`) — and on both
channels whether or not an image exists, since a mode icon that
is no SF Symbol takes the title fallback; the updates row EXISTS
only while an update was found — the pending reminder, the
channel's own answer (#1536) or an offer the driver holds — and
names that offer's step, read from `UpdatePromptDriver.menuStep`
and never stored (#4305, `UpdateRowStepTests`); asking for a
check is the Settings footer's (`UpdateReminderTests`,
`UpdatesRowTests`). The pending fact also takes a held offer that
becomes ready or fails out of the user's sight, through
`UpdatePromptDriver.stepChanged` alone, whoever moved the phase,
and the window or popup showing that step clears it
(`UpdateOutOfSightTests`).

**A check `check_for_updates` starts goes through
`AppUpdating.userCheck`, never `checkForUpdates()`, and
its answer comes from the step that acted, through the one
`UpdateCheckSteps` order Sparkle's own check takes** (#4185,
`UserUpdateCheckTests`); the Settings footer's row greys instead
and calls `checkForUpdates`, and the quick menu's row
checks through the popup's channel below.

**Draw the driver's held offer in the icon's popup, never a second
one (#4305).** Move it between popup and window only through
`HeldUpdateOffer.move(to:presenting:)` (`HeldUpdateOfferTests`).
Open the popup from the icon and its menu row alone, through
`UpdatePopupChannel.openFromIcon()`, and send every other door to
the window (`UpdatePopupDoorsTests`). Spend `checksFromIcon` on the
check or on the offer Sparkle resumes without one, and clear it at
the cycle's end (#4345, `UpdatePopupIconCheckTests`). Let the popup take the
icon's click only through `clickOpensPopup`, so a state that
outranks the update's dot keeps the menu (`UpdatePopupClickTests`),
and read the last shown version from `UpdateShownRecord`, never
from `WhatsNewRecord`: seeing the popup is not reading the notes.
Hand Return to the step's button from the panel itself, since a
SwiftUI default button in a borderless panel did not take it
(measured on macOS 27.3, `UpdatePopupDoorsTests` ▸
`returnPressesPrimary`). Let a lost key close the popup a turn
later, never at once, or moving the offer into its window answers
Later for it (`UpdatePopupClosingTests` ▸
`handOverAnswersNothing`).

**Hold an offer before its download only while its mark or its
surface shows it (#4342).** Sparkle runs no scheduled check while an
offer is unanswered, so one held unseen hides the next version.
Answer Later for an undownloaded scheduled offer whose version this
Mac has shown (`UpdatePopupDoorsTests` ▸ `shownLetsTheNextOneIn`)
and for a popup whose screen went away (`UpdatePopupClosingTests` ▸
`screenGone`). A ready or failed update stays held and takes the
mark.

**Take the icon's press from `StatusItemHandle.onPress` alone, and
hand the click between popup and menu only through `syncClick()`,
once, after the press is answered (#4305,
`UpdatePopupClickTests` ▸ `pressSettlesOnce` and `closeOrder`).**
On macOS 27 wire the button's action for right presses only, and
set the item's expanded-interface delegate exactly while it carries
no menu: the delegate outranks a menu, and `highlight(true)` draws
nothing there (measured on macOS 27.3). No test reaches that
private wrapper, so a change to it owes a device check. A
highlighted icon reports no further left press, so the popup's
press watch closes it (`UpdatePopupClosingTests` ▸
`highlightedIconCloses`).

**Keep every update answer a user can meet KiwiDesk's own — the
window's, or the icon's popup for a check started there and its
offer (#1542, #1849, #3903) — and leave the reminder DECISION to
the policy.** `UpdatePromptDriver` routes every phase
after the offer — download, preparing, installing, a failure —
to that surface while one is open, and defers to the standard
driver otherwise; of the no-update reasons only "on the newest
version" and "newer than the feed's newest" are the window's. A
failure while the user's checking window is up is the window's,
naming the connection only for a fetch failure
(`UpdateCycleObserver.isFetchFailure`), its Try Again starting
the check through the same one-shot cycle-end flag as a dropped
parked offer — **a setter of that flag guarantees Sparkle's
cycle ends after it**, or a later scheduled cycle's end starts a
check nobody asked for (`UpdateCheckFailedTests` ▸
`tryAgainChecksAtCycleEnd`); the other no-update
reasons, a failure with no update window open and an
information-only offer stay Sparkle's
(`UpdateWindowRoutingTests`, `UpdateUpToDateTests`,
`UpdateCheckFailedTests`). The window
is ONE slot, `UpdatePromptDriver.current`, changed only through
`replace(with:presenting:)`, which puts the new state up and
keyed BEFORE the old one closes — a closing key window hands
focus back and Core reverts the new one's report as a z-order
echo — and ends the old state's work with it (`UpdateCheckingTests`
▸ `answerIsUpFirst`, `offerIsUpFirst`,
`cancelDuringFetchEndsTheAnswer`). A check asked for while an
update window is open brings that window forward instead of
narrating a new check, and Try Again's check takes a door past
that bring-forward (`UpdateUpToDateTests` ▸
`openSessionNarratesNoCheck`, `UpdatePromptWiringTests` ▸
`liveUpdaterFeedsTheWindow`) — save a parked scheduled offer not
yet downloaded, which the check answers Later through
`UpdatePromptDriver.dropParkedOffer` and starts afresh at the
cycle's end through the driver's own one-shot flag, never through
Try Again's `retry`, whose re-find installs without asking (#3139,
`UpdateParkedOfferTests` ▸ `freshCheckOffers`). Bypassing `super` there also
bypasses the policy's delegate answers, so the own path asks the
policy through its own doors (`offerArrived`,
`offerNeedsAttention`, `offerGotAttention`) and never writes
`updatePending` itself.
Three orderings are Sparkle 2.11.0's and a bump re-checks them
beside #1011's: the ready-to-install prompt is HELD until the
second press, and a session that fails meanwhile is answered by
the acknowledgement alone, the held reply dropped, since answering
both aborts it twice (#4305, `UpdateTwoStepTests`); a parked
offer dismissed before its download leaves Sparkle no resumable
update, so the check after it fetches the feed (#3139), while a
downloaded or installing one is resumed without a fetch and is
not dropped; and Try
Again's check starts at
the update cycle's end (`updater(_:didFinishUpdateCycleFor:)`,
after `sessionInProgress` clears), since a check started inside
the ending session only re-shows the offer
(`UpdateSessionTests`, `UpdateCycleObserverSelectorTests`,
`UpdatePromptWiringTests` ▸ the window's hand-offs).

**Closing the update window never cancels, and only the second
press counts as an install (#4305).** Route Escape, ⌘W, the
close button and the popup's outside click through `UpdateSession.close()`, and leave stopping a
download to `cancel()`. Mark the notes read and the relaunch owed
in `onInstalling`, just before the `.install` that restarts, never
at Download (`UpdateTwoStepTests`). Ask `offerOpen`, never whether
an offer is held, before letting one hold What's new back or
answer in its place (`UpdateOutOfSightTests` ▸
`onlyAnOpenOfferOutranks`).

**"What's new" is the second pending fact under the same rule
(#1542).** It has ONE home, `WhatsNewCoordinator.waiting`, reached
through the updater's `whatsNew` and read at render; the mark is
composited once, its words picked by rank — a waiting update
outranks the notes of one already installed — and its row exists
only while it waits (`UpdateReminderReadNotStoredTests`,
`WhatsNewSurfaceTests`). The window opens only on a launch the
USER started and the permission tour does not own — with ONE
exception, the relaunch after the update window's own Install,
which Sparkle starts rather than the user: it opens whatever the
origin, still never over the tour, before boot so it can narrate
it, and only once the installer took over, since a press whose
preparation or installer fails relaunches nothing (#1667,
`WhatsNewRelaunchTests`, `UpdatePromptWiringTests` ▸ the launch
origin). The origin is read from the open-application Apple event at the top of
`applicationDidFinishLaunching`, where it is current (nil in
`applicationWillFinishLaunching`, measured 2026-09-24), and a
launch with no event to read is unknown and takes the mark, never
the window. The service agent starts the binary directly, whose
open event carries no login mark, so a launch the agent spawns is
told by `ServiceManager.launchMarker` in its environment, read
first; a new direct-launch path owes a marker of its own
(`UpdatePromptWiringTests` ▸ the launch origin,
`WhatsNewSurfaceTests`).

**A stopped sync is the third pending fact under the same rule
(#3088).** Read Core's `SyncFollower.status` through the status
item's provider at render, never a copy; its nudge is a render.
Rank its words between an update offer and What's new, keep it
on the healthy and idle icons only, and build its Sync Paused…
row only while the fact holds, beside Update Available… when both
hold (`UpdateReminderReadNotStoredTests`, `SyncStoppedMarkTests`).

**The support strip's "What's new" opens the same window on a
click and answers nothing (#2308).** It goes through
`WhatsNewCoordinator.browse()` alone, from the strip alone;
`open_whats_new` reaches `browse(at:)` from the app delegate's hook
alone and takes the same rank (#4185, `HomeSupportStripTests` ▸
`notesHaveOneDoor`, `WhatsNewVersionTests`): an update offer on
screen comes forward instead and owed notes open as owed, through
`show()`, which then
replaces the browsing window — the coordinator holds ONE What's
new window, so one trail and one owner. The browsing window never
writes `waiting` and never calls `markAnswered`; its read
re-checks the screen before it opens (`WhatsNewBrowseTests`).

**A spotlight row's "Show me" hides What's new WITHOUT answering
it, and every way out of the trail ends it (#2038).** Settings
lands on the row's control through `SettingsModel.land(on:)` —
the one door that asks for a `pendingReveal` in Settings, so a
search result, a page's own link, a bar menu's row, the tour and an
adoption land the same way (`WhatsNewTrailWiringTests` ▸
`oneRevealWriter`); the tour's landing while Simple shows is the one
other door, written by `landFromTour` alone and spent by
`SimpleScreen` alone (#3290, `SimpleMacChecklistTests`) — and
carries a
banner back; the trail has ONE owner, `WhatsNewCoordinator`,
which ends it whenever What's new is fronted or answered, so the
banner never outlives the window its Back returns to, and a
Settings close re-presents a hidden What's new unless a waiting
update OFFER holds the screen — the user's own check and its
answer do not (#1542's rank; `WhatsNewHandoffTests`,
`WhatsNewTrailWiringTests`). Its Next and × move no
destination, so `stateTrailFocus` records the input source
itself before the shell states focus (#991, #996).
