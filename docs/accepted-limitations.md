---
title: Accepted Limitations
description: Behaviors that are bugs by design — each with its architectural root and, where planned, the real fix.
---

# Accepted limitations

Some behaviors are *bugs by design* — accepted consequences of a
settled architectural trade, not defects to fix — and each row
below names the trade, its architectural root and the real fix
where one is planned. OS-blocked-by-SIP items are a separate
class — see
[Blocked by macOS (SIP)](design-decisions.md#blocked-by-macos-sip).

| Behavior | Why it's accepted | Architectural root | Escape hatch / planned fix |
|---|---|---|---|
| On **macOS 27.3** KiwiDesk cannot move every window to another macOS Desktop, or bring sticky windows along. `move_to_desktop` and `move_to_desktop_and_follow` refuse; what still works there is below the table. `open_in_background` reaches no Desktop you are not on. A Desktop KiwiDesk first sees on 27.3 keeps its profile binding by number ([why that matters](spaces-and-desktops.md#a-binding-follows-its-desktop-not-its-number)). | macOS refuses the request, and what it still accepts for one window does half the job: another app's window stays where it is. macOS has no shortcut of its own that moves a window. | From 27.3, macOS's window manager rejects every operation on the window-management bridge, which is the only way to move one window on its own that works with SIP on ([#3931](https://github.com/KiwiCanopy/KiwiDesk/issues/3931)). | Move a window in Mission Control. KiwiDesk tests the bridge at each launch, so every move returns if a later macOS opens it again. |
| A window [tiled over a float rule](lua-reference.md#make_tiled) floats by the rule again after an in-place restart (an update's Install and Relaunch, `kiwidesk service restart`) when its app lists it only after the restart's replay. | The Tile lives as long as the window, and the restart carries it only for windows already tracked when the replay runs; floating again is the safe direction, since the rule still names the window. | The Tile is session state carried on the in-place capture (`WindowSession.tiledOverRule`) and taken back by `adoptTilesOverRule` at the restore ([#2975](https://github.com/KiwiCanopy/KiwiDesk/issues/2975)). | Tile the window again. |
| Swapping which bar a shared edge shows while the first is still leaving (four fifths of `animations.reveal_duration`) — hiding one bar and showing the other on the same edge in quick succession — makes the arriving bar join the leaving one — opening out of it, as a bar joining a shown shelf does — instead of sliding in from the screen edge. | The reveal slides the shelf's whole content as one layer inside one still panel, which is what keeps it smooth on the glass ([Design Decisions ▸ App Bar](design-decisions.md#app-bar), *A shelf can hide*); two bars on one edge therefore cannot travel separately. | `ShelfOverlay` plays one reveal motion on its content, and a show during a retract takes the shelf back as a join ([#2500](https://github.com/KiwiCanopy/KiwiDesk/issues/2500), closed as not planned; `ShelfRevealSwapTests` pins the end state). | None planned — a per-bar slide was weighed and not planned (#2500): on a Plain shelf both bars share one plate, so sliding them separately would split that plate in two mid-flight and fuse it again at the end, showing two separate bars for the swap — what the fused shelf exists to avoid — and a motion right under Boxed alone is no fix. The shelf ends on the arriving bar alone either way. |
| On a synced config folder, a save can replace a file the sync client is still writing, if KiwiDesk reads it half-written; the broken copy is kept only on the Mac that saved. | One policy for a file no reader can decode: overwrite it after keeping a copy, rather than block every later save to it ([#2324](https://github.com/KiwiCanopy/KiwiDesk/issues/2324), ruling 13). | `CorruptFile.keepBeforeOverwrite`, which every store's write door takes after its newer-format refusal (`CorruptFilePolicyTests`); the copy lives in `~/Library/Application Support/KiwiDesk/migration-backups/`, which does not sync. | Restore from `migration-backups/<path>.corrupt` on the Mac that saved, or from the sync client's version history. |
| Deleting a macOS Desktop leaves its profile binding **dormant**: the row stays, labelled with the number the Desktop was last seen at and badged *not present*, and does nothing until you re-point it. The one Desktop macOS destroys when you unplug a screen comes back, binding and all, when the screen returns. | A binding is filed under a private identifier KiwiDesk stamps into each Desktop's own settings, and the only guess for re-attaching a record whose stamp is gone is the Mission Control number — the silent wrong-Desktop behaviour it replaced ([a Desktop is its stamp, not its number](design-decisions.md#profiles)). | `DesktopKey.identity` keys `profile_bindings`; a record whose Desktop no reading can name is held, not pruned, since an unplugged screen's Desktops come back with their stamps ([#1147](https://github.com/KiwiCanopy/KiwiDesk/issues/1147), `DesktopBindingIdentityTests`). | Pick the profile again on that row in **Profiles per macOS Desktop**, or clear it. On a Mac where the stamp cannot be written, bindings key by the Mission Control number and behave as they did before. |
| A sticky window that [`sticky.set_desktop_reach`](lua-reference.md#stickyset_desktop_reach) or `override_sticky_reach` carries across Desktops and that is closed within a few seconds *after* a Desktop switch keeps its tile for a few reconcile beats — bounded — before KiwiDesk drops it. | For a beat after a switch a carried sticky window is absent from every reading KiwiDesk has — its AX element dies as it leaves the visible Space, on a native app before KiwiDesk hears of the switch and on an Electron app about two seconds after, and the compositor has not drawn it on the arriving Desktop yet — so it is indistinguishable from a window that was just closed, and refusing the removal briefly is what keeps a carried window's slot, sticky scope and reach pin through the switch ([sticky reach](design-decisions.md#sticky-reach-spans-macos-desktops-1145)). | The removal-distrust gate's carried arm (`EventLoop.carriedWindows`, [#1145](https://github.com/KiwiCanopy/KiwiDesk/issues/1145)) refuses a carried window's vanish census-blind on the [#1157](https://github.com/KiwiCanopy/KiwiDesk/issues/1157) episode's recheck budget, each refusal arming the follow-up reconcile that converges a true close (`CarriedRemovalTests` pins the bound); the reach-departure arm (`EventLoop.reachAwaitsCarry`, [#1215](https://github.com/KiwiCanopy/KiwiDesk/issues/1215)) refuses a gesture departure's vanish the same way while the WindowServer still hosts the window on the Desktop you just left and KiwiDesk has not yet heard of the switch (`ReachDepartureRemovalTests`). | Wait it out — the rechecks drop the tile within a second or two; focusing the app reconciles it sooner. A sticky window closed in the fraction of a second *before* KiwiDesk hears of a switch waits out the same rechecks. A switch KiwiDesk itself dispatches promises the carry ahead of the OS ([#1213](https://github.com/KiwiCanopy/KiwiDesk/issues/1213)); on a *gesture* switch (a swipe, Ctrl+arrow, Mission Control) the window is carried like any other ([#1215](https://github.com/KiwiCanopy/KiwiDesk/issues/1215)). |
| A window closed **while in native fullscreen** (⌘W on the last tab of a fullscreen browser window, say) keeps its tile for a beat or two after macOS drops back to the Desktop — bounded — before KiwiDesk drops it and hands focus on. | Some apps (Zen, and Firefox behind it) order the real window out for the fullscreen transition's beat on both ends — absent from the app's Accessibility window list *and* from the on-screen census while the compositor still hosts it — so a vanish of a window last read in fullscreen, whatever its app, or one the compositor hosts on a fullscreen Space, is refused briefly, and a window that really closed while fullscreen looks the same at that moment ([#1272](https://github.com/KiwiCanopy/KiwiDesk/issues/1272)). | The removal-distrust gate's fullscreen arm (`EventLoop.fullscreenRemovalArmIsOpen`, [#1272](https://github.com/KiwiCanopy/KiwiDesk/issues/1272)) refuses the vanish census-blind on the [#1157](https://github.com/KiwiCanopy/KiwiDesk/issues/1157) episode's recheck budget; `FullscreenRemovalTests` pins the bound. | Wait it out — the rechecks drop the tile within a second or two; focusing another app reconciles it sooner. |
| A Space named on `move_to_desktop` for a **hidden** Desktop is dropped, silently, if the window has not left within about five seconds — a slow app, or a move the bridge accepted and never applied — and the window then rejoins the Space it left. | The name is a debt paid at the window's departure, and an unbounded one would attach to a close minutes later ([a Desktop move's explicit Space is paid at the departure](design-decisions.md#a-desktop-moves-explicit-space-is-paid-at-the-departure-1150)). | `PendingSpaceAssignment`, bounded at `FollowFocusIntent.drainWindow` like the follow's own debt ([#1150](https://github.com/KiwiCanopy/KiwiDesk/issues/1150), [#1007](https://github.com/KiwiCanopy/KiwiDesk/issues/1007); `PendingSpaceAssignmentTests`). | `move_to_space` once that Desktop is shown, or `move_to_desktop_and_follow`, which takes you there with the window. |
| Returning to a macOS Desktop whose previously focused window takes **more than about five seconds** to come back — or never does, because it was closed from another Desktop — restores the space but not that focus: whatever macOS itself brought forward keeps it, and KiwiDesk's own post-switch refocus stands down. Until you next leave that Desktop with a window focused, each return holds the same stale entry for the same few seconds. | The remembered focus is a debt paid at the window's own arrival, an unbounded debt would fire minutes later at a switch it was never about, and paying it to some *other* window would be the first-in-row jump the fix removed ([a Desktop switch is not a close](design-decisions.md#a-desktop-switch-is-not-a-close-1207)). | `DesktopMemory.returnFocus` is a second `FollowFocusIntent`, bounded like the follow's at `drainWindow` ([#1007](https://github.com/KiwiCanopy/KiwiDesk/issues/1007), [#1207](https://github.com/KiwiCanopy/KiwiDesk/issues/1207)); the create fold pays it and `desktopSettle` stands down while it is owed (`DesktopFocusPaymentTests`). | Focus the window yourself; the next departure from that Desktop records the fresh focus and the return is right again. |
| In a **Track** space set to *focused track*, with Desktops bound to different profiles that share a Space name, a column can gain an extra divider right after a Desktop switch — one track drawn as two — and it lasts until you next leave that Desktop. *Own track* — the default — is unaffected. | For a beat after a switch the departing Desktop's windows are still in the row beside the arriving ones, a departing track head hands its divider to whatever sits next to it, and a handed break is never handed on, so the stray divider is bounded to one stay ([#1387](https://github.com/KiwiCanopy/KiwiDesk/issues/1387), owner ruling 2026-09-15). | `Space.handedBreaks` marks a handed break; the one hand-off door drops it when the holder leaves, and its head takes its own back on return (`ReturningSlotTrackFoldTests`); refusing the hand-off across Desktops would need the state fold to know which Desktop a window is on, which [#1230](https://github.com/KiwiCanopy/KiwiDesk/issues/1230) rules it never stores. | Switch Desktops and back. Moving the window that holds the stray divider to a neighbouring track drops it too, merging the column behind it until its own head returns. Not measured on a device yet — file the log if it shows. |
| With **Displays have separate Spaces** on, a Desktop switch on a **secondary** screen (one without the menu bar) does not restore that Desktop's focused window: the first window to re-list may take the focus. The main screen's Desktops are the ones that remember. | The focus a return owes is recorded for the main screen's Desktop, the one that chooses the profile ([#888](https://github.com/KiwiCanopy/KiwiDesk/issues/888); ruled a residue, not a scope, [#1207](https://github.com/KiwiCanopy/KiwiDesk/issues/1207)); [#1230](https://github.com/KiwiCanopy/KiwiDesk/issues/1230) moves that screen's Space, so the residue is the focus alone. | `showSwitchedScreens` moves that screen's Space from the one reading `switchedDisplays` takes, but the #1207 focus debt is recorded at the focus REPORT against the native Space it was honored on and paid by the create fold when the owed window re-lists — neither of which the secondary arm reaches, since the debt is owed per Space while the arm moves a screen (`SecondaryDisplaySpaceTests`; [design decisions](design-decisions.md#a-desktop-switch-is-not-a-close-1207)). | Make the screen you switch Desktops on the main one (System Settings ▸ Displays, drag the menu bar), or turn *Displays have separate Spaces* off so every switch is the main screen's. |
| Every keyboard focus destination in Settings that is not a text field — the layout picker a space deletion lands on, the Screens page's space chips, buttons and pop-up menus generally — is unreachable unless **System Settings ▸ Keyboard ▸ Keyboard navigation** is on (off by default as observed on macOS 26.6.1, 2026-08-11). With it off, an assignment lands nowhere and focus falls to the search field at the top of the window. | What is missing is a system-wide user preference; routing focus to the nearest text field instead is the top-of-window outcome the rule forbids, and no test can see the difference, since a source needle proves a destination was named and never that focus arrived. | macOS decides which control classes may become first responder from `AppleKeyboardUIMode`; an app may read the user's choice but must not set it, and `@FocusState` assignments to a control the system refuses are dropped silently ([#678](https://github.com/KiwiCanopy/KiwiDesk/issues/678) Phase 4 pass 10; the obligation is in `.claude/rules/gui-layout.md` ▸ The keyboard path). | Turn Keyboard navigation on — every documented keyboard path then works. The user guide says so in [Using Settings from the Keyboard](user-guide.md#using-settings-from-the-keyboard); VoiceOver users need nothing, its cursor being independent of the setting. |
| With **VoiceOver on**, opening a Settings **drawer** while the VoiceOver cursor sits on some *other* element — a row near the top of the page, the drawer further down — makes VoiceOver scroll that element back into view and read it out again; keyboard focus was not seen to move, and nothing is lost, but the page has scrolled away from what was just opened. Whether any *other* layout change in Settings does the same is **unmeasured** — [#989](https://github.com/KiwiCanopy/KiwiDesk/issues/989)'s question. | The behaviour is VoiceOver's own cursor handling over a focus model that is the platform's — there is no repro with VoiceOver off, removing the drawer's expansion animation changed nothing ([#988](https://github.com/KiwiCanopy/KiwiDesk/pull/988)), other applications were heard re-announcing on a state change the same way (device session 2026-08-25, macOS 26.6.2) — and forcing keyboard focus onto a clicked button is refused because the north star binds behaviour to the platform (the same reasoning that keeps the focus ring the platform's, #833). | SwiftUI on macOS does not give a `Button` or a `Menu` keyboard focus when it is clicked (device session 2026-08-28, macOS 26.6.2, Full Keyboard Access ON; observed on the drawer's own header button and on Layout Defaults' anchor menu), so the VoiceOver cursor stays parked where focus last was; revealing the drawer rebuilds the accessibility element list under the window — which no arrangement of `SettingsDisclosureStyle` avoids — and VoiceOver answers a changed tree by re-resolving the element under its cursor. KiwiDesk sets keyboard focus at most once per navigation — the content pane, on a push the platform would itself have moved focus for (`SettingsView`, [#996](https://github.com/KiwiCanopy/KiwiDesk/issues/996), [#991](https://github.com/KiwiCanopy/KiwiDesk/issues/991)) — and a CLICKED navigation states no destination at all ([#961](https://github.com/KiwiCanopy/KiwiDesk/issues/961), [#989](https://github.com/KiwiCanopy/KiwiDesk/issues/989)). | Move the VoiceOver cursor to the drawer with VoiceOver's own commands and open it from there, so the cursor and the change are in the same place, rather than clicking with the mouse while the cursor is parked elsewhere. Stated as the shape of the repro, not as a measured workaround: what was observed was the cursor on a row at the top and a click at the bottom, and the cursor-on-the-drawer case has not been tried. |
| Within the first **~12 s after starting VoiceOver** while a KiwiDesk window (Settings) is focused, one **clickless** cross-app focus change (cmd-tab, app-driven) is returned once — focus comes back to the KiwiDesk window. A **click** is always honored and clears the return; focus coming back to KiwiDesk on its own clears it too, and it fires at most once per VoiceOver start. | When the accessibility control process VoiceOver starts yields, macOS re-activates the most recent *regular* app — KiwiDesk is an accessory (menu bar) app, so activation lands on the previous app 3–8 s later — and that handoff is indistinguishable at OS level from a deliberate clickless focus in the same window ([#958](https://github.com/KiwiCanopy/KiwiDesk/issues/958)). | `KiwiCore+AccessibilityReturn.swift` owns the one-shot debt, armed only when an accessibility system process takes the ignored-panel flag while a window of KiwiDesk's own pid is focused; the click escape, fulfilment, expiry and one-shot are pinned by `AccessibilityReturnTests`. | Click the window you want — a click always wins — or wait out the grace; a returned cmd-tab needs one more press. |
| An app owning no normal (layer-0) window at all — on any Desktop, on any space — when KiwiDesk boots is first observed, and has its Accessibility tree materialized, by the startup sweep: after the rest of the boot scan, ~1 s, and the sweep's own duration for the last app in its queue. Its windows can appear and get tiled a beat after apps the boot scan warmed eagerly, and one it opens during the scan returns to its Space but not to its saved slot. Chromium/Electron apps that are slow to show their first window are the affected class; an app whose windows are merely on another Desktop, on another space, or minimized is warmed eagerly. | The AX warmup is the slowest part of boot (Electron/WebKit answer lazily, 100–300 ms each), and paying it for every windowless helper made time-to-managed scale with apps *running*, not windows *showing*. | The boot scan visits only apps the WindowServer reports as owning a normal window (`AXHelper.pidsWithNormalWindows`), and every app where that read names none; everything else waits for the next reconcile — at latest the startup sweep, which begins 1 s after boot and is itself chunked ([#801](https://github.com/KiwiCanopy/KiwiDesk/issues/801)); an app the sweep's budget defers waits for the post-pass drain on top — whose warm-on-reconcile promise `StartupWarmupSkipTests` pins ([#662](https://github.com/KiwiCanopy/KiwiDesk/issues/662)). | None planned — the ceiling is the sweep's schedule plus its length, and an app that shows a window sooner is warmed by the reconcile its own activation triggers. |
| An app whose boot work exceeded the 500 ms per-app budget has its windows tiled after its pass, not in the first arrangement — a beat later, and one turn per deferred app, so the second slow app on a session waits behind the first. The affected class is an app whose AX calls block: the measured case cost 5011 ms by itself. The full reasoning is [Design Decisions ▸ Boot](design-decisions.md#boot-the-wait-is-narrated-never-hidden). | One app's AX work cannot be divided, so deferring is the only bound available from inside a blocking call, and the alternative is every other app on the desk waiting for that one — the whole ~10 s boot the chunking exists to end. | A chunked pass raises a per-app budget consulted between blocking AX calls (`EventLoop.openAppBudget`); past it the app's remaining work is dropped, its name logged, and a post-boot drain reconciles it unbudgeted, one per turn (`BootAppBudgetTests`, [#803](https://github.com/KiwiCanopy/KiwiDesk/issues/803)). | None planned — the deferral completes on its own, and activating the app heals it sooner still. The boot log names the app and its eventual cost, which is what a report needs. |
| When KiwiDesk boots, the window-rule re-check that the matched profile's apply would run is postponed to a pass beginning ~1 s after boot — **plus that pass's own duration**, since it is chunked. Where the profile's rules differ from the ones already installed, a window the profile floats is tiled by the boot's first arrangement and floats a beat later; where they resolve to what is already installed, the postponement still applies to the rest of that pass — a window only the later pass discovers returns to its Space but not to its captured slot. A switch to a Desktop bound to another profile postpones the same re-check to the switch's own pass, which applies once its window lists are read — within 0.4 s, and for an app slower to answer when its list arrives: the switch's first arrangement places a window under the outgoing profile's verdicts, and that pass re-places it ([#2347](https://github.com/KiwiCanopy/KiwiDesk/issues/2347)). | A second full `reconcileAll` inside boot, unchunked and unbudgeted, pays one AX-unresponsive app's cost a second time — a measured 10.3 s `scan` figure against a 4.9 s scan ([#836](https://github.com/KiwiCanopy/KiwiDesk/issues/836)) — and a visible re-settle in a narrow case is cheaper than a frozen menu bar in every heavy one. That pass now reads each app in the background, so a second one would no longer freeze the menu bar, but it would still ask every app twice within a second. | `reconcileAll` is never cut short (accessibility-boot-scan.md — the per-app budget is raised for a queued step, never for a pass), and a float verdict is stored per window at reconcile time (`recheckFloat`), not read from the rules at retile, so the rule write alone cannot re-classify. `setResolvedWindowRules` skips only where a pass it can defer TO is already queued — boot until its tail arms the startup sweep, with `drainDeferredBootApps` covering an app the scan gave up on (`defersWindowRuleReconcileToSweep`), `loadConfig` mid-write, which runs one itself on the way out (`defersWindowRuleReconcile`), and a bound Desktop switch's apply, whose switch requests one right after its handler (`defersRuleSweepToSwitchPass`; `DesktopBindingRuleSweepTests` pins its arm, `DesktopSwitchRuleSweepSeamTests` the pass that follows) — the bound argued once on `mayReconcileWindowRulesNow`; `BootWindowRuleReconcileTests` pins the four arms, `StartupSweepWiringTests` the tail still arming the sweep, `BootDeferralWiringTests` the flag's own four writes. | None planned — the ceiling is the sweep's schedule plus its length, the same band as the windowless-app warmup skip above. Switching profiles by hand after boot asks every app at once; each app's windows follow when it answers, a few milliseconds for most, so a window the profile floats can be tiled for a moment first. |
| A **shortcut** pressed while the menu-bar mark is dimmed acts on the windows scanned **so far**: it may tile a partial desk, which the first full arrangement then corrects. The CLI cannot reach this — the socket only starts in the boot tail, so a command sent mid-scan fails to connect. | Hotkeys are armed with the config, before the scan, and a bound key is not a surface that can be greyed the way the quick menu greys its two incomplete-state rows ([#801](https://github.com/KiwiCanopy/KiwiDesk/issues/801); queuing is ruled out in [Design Decisions ▸ Boot](design-decisions.md#boot-the-wait-is-narrated-never-hidden)). | Boot defers event-driven retiles per pass chunk and runs one arrangement in its tail (`defersEventRetiles`, `KiwiCore+Boot`); a command dispatched mid-scan retiles the state that exists at that moment. | Wait for the mark to return to full strength — that is the ready signal ([#802](https://github.com/KiwiCanopy/KiwiDesk/issues/802)) — or re-issue the command, which then acts on the whole desk. |
| A window that every event-driven adoption path missed (a fresh-launch app whose AX notifications never registered, a document window dropped by a mid-launch transient filter) floats unmanaged for up to ~5 s before the periodic heal adopts it, a missed window sitting on **another macOS Desktop** waits until that Desktop is next shown, and a KiwiDesk started while the screen is **locked** adopts its windows within one heal tick after the unlock ([#1285](https://github.com/KiwiCanopy/KiwiDesk/issues/1285)). | A refused `AXObserverAddNotification` emits nothing, ever, so a timed backstop is the only pass guaranteed to come — the ~5 s cadence keeps a healthy tick at one ~1 ms WindowServer census with zero AX reads — and AX cannot list another Desktop's windows at all, the observation limit behind the Desktop-switch animation row below (the WindowServer can, which is what the away ledger reads — [#1146](https://github.com/KiwiCanopy/KiwiDesk/issues/1146) — but adoption still needs AX). | `EventLoop.healSweep` reconciles only where the on-screen census names a window id that is not tracked (id membership, never a count) and repairs failed observer registrations (`AdoptionHealTests`, [#675](https://github.com/KiwiCanopy/KiwiDesk/issues/675)); the transient filters queue a ~0.75 s one-shot re-track of their own; the Desktop switch's batched sweep covers the other-Desktop case, read off the main actor ([#2347](https://github.com/KiwiCanopy/KiwiDesk/issues/2347)) and census-gated ([#1037](https://github.com/KiwiCanopy/KiwiDesk/issues/1037)) so it reads only apps tracking or showing a window, with the Desktop settle sweeping any arrival the switch notification beat. | Activating the app heals it immediately — its activation reconcile runs the same repair and adoption, ahead of the sweep. |
| Under fast focus churn, a never-closed window whose app transiently under-reports its AX window list **and** which the WindowServer's on-screen census also fails to vouch for — a raised-layer window, or one the compositor is mid-transition on — can still lose its tile as a spurious close, until the adoption heal re-tracks it (the row above's band). A layer-0 window the census still shows is protected: its removal is refused. | The census is the only second witness available, it may only ever **refuse** a removal, never cause one — it omits other-Desktop windows exactly as readily as AX does, the same one-way trust the hidden-app drop rules ([#913](https://github.com/KiwiCanopy/KiwiDesk/issues/913)) — and it reads layer-0 on-screen windows only, so what it cannot vouch for keeps the pre-gate behavior. | The removal-distrust gate in the reconcile sweep checks a non-hidden, non-minimized close candidate (outside the brief Desktop-switch grace, where the census double-exposes both Desktops) against one on-screen census and refuses a listed window's removal, one log line and bounded follow-up reconciles per continuous-absence episode (`RemovalDistrustTests`, [#1157](https://github.com/KiwiCanopy/KiwiDesk/issues/1157)); the heal (`EventLoop.healSweep`, [#675](https://github.com/KiwiCanopy/KiwiDesk/issues/675)) stays the backstop for what the census cannot see. | Focusing the app reconciles it sooner — its activation reconcile re-adopts ahead of the sweep. |
| A bar with the `liquid_glass` finish on shows its plain **solid** shape on macOS earlier than 26. | Liquid Glass is a macOS 26 API (`NSGlassEffectView`); the boolean round-trips so a shared profile stays portable, an older machine shows the underlying `boxed`/`plain` shape, and the GUI never *offers* the toggle below 26, so an imported setup carrying the finish reaches this state invisibly there. | The stored `liquid_glass` value is portable; only the render path is `#available(macOS 26)`-gated (`glassEnabled`), painting the solid shape without rewriting the field ([#390](https://github.com/KiwiCanopy/KiwiDesk/issues/390)). | Use macOS 26+ to see the glass; there the `fill_color` tints it (#408). |
| With the `liquid_glass` finish on and a **light** `fill_color` — the bundled **Clean Light** palette ships one — each AppKit glass surface (the bars, the overflow marks, the hover peek and the plates a Space switch slides) picks its own light or dark variant from what lies behind it, so on a very dark wallpaper two of them could render different shades. Not observed; reasoned from the mechanism. A dark fill (the default, and every other bundled palette) pins every bar surface to the dark variant. | macOS decides a Liquid Glass view's variant per view from the backdrop it samples and holds the verdict, and only the dark variant can be pinned publicly on AppKit glass, which every bar surface is — `.aqua` is the appearance the bars already carry and the material keeps adapting under it, while a light pin would take a private `_adaptiveAppearance` write with no public fallback ([#1308](https://github.com/KiwiCanopy/KiwiDesk/issues/1308); [the glass variant is pinned from the Fill](design-decisions.md#app-bar)). | `GlassTint.apply` sets the glass view's `appearance` to `.darkAqua` for a fill under the `wantsLightInk` threshold and to nil above it — the OS's own scheme (`GlassTintPinTests`). | Pick a darker Fill (Looks & Animations ▸ Colors & glass) or any bundled palette other than Clean Light. A sighting with the wallpaper, reported on #1308, is what would turn "unmeasured" into a number. |
| A Desktop switch whose bridge set was **accepted but silently declined** by the WindowServer — a class never yet observed for this operation, but documented for sibling bridge operations — would leave that screen's origin space hidden with the target never made current: a mostly blank Desktop until the next genuine Space gesture. KiwiDesk logs `<verb>: the switch did not land …` ~600 ms later and does not auto-recover. | Re-issuing the set on an unmoved pointer cannot be told apart from the user having already gestured back within the verify window, so auto-recovery would fight a real gesture to guard against a failure class never observed on this operation ([#1023](https://github.com/KiwiCanopy/KiwiDesk/issues/1023)). | "Performed is not applied" is the bridge's contract (`.claude/rules/os-private-apis-bridge.md`): an asynchronous operation returns nothing, so acceptance proves dispatch, never application, and the deferred re-query of the per-screen space pointer distinguishes a dropped set but not who moved the pointer since. | Any genuine Space gesture (swipe, Ctrl+arrow) restores a consistent state; the log line names the case for a report. |
| With **"Displays have separate Spaces" on**, profiles follow the **main screen's Desktop** ([#888](https://github.com/KiwiCanopy/KiwiDesk/issues/888)): a swipe on a secondary screen retiles its arrived windows but never selects a profile, and a binding on a Desktop that lives on a secondary screen never fires while that arrangement stands. | One active profile means one binding authority, and the main screen is the smallest ruling that keeps bindings well-defined under the macOS default, with no per-screen profile machinery. | Desktop routing resolves one active profile for the whole screen setup, not a per-screen profile tuple ([#8](https://github.com/KiwiCanopy/KiwiDesk/issues/8)); the trigger is the main screen's current Desktop (`SpaceTopology.activeDesktopNumber`). | Bind the Desktops your main screen shows — the card's intro names the semantics. Per-screen active profiles are a possible future shape, taken up only on demonstrated demand. See [Desktop→profile bindings key to the main screen's Desktop](design-decisions.md#spaces-profiles--config-ownership). |
| In the **split layouts** (BSP, Stack, Grid, Track), an app's **own enforced minimum** is honored only once KiwiDesk has learned it from the sizes the app refuses, so a window arriving can overlap its neighbour for about a second ([#1254](https://github.com/KiwiCanopy/KiwiDesk/issues/1254), [#1439](https://github.com/KiwiCanopy/KiwiDesk/issues/1439)); what a layout does with a learned minimum is [When windows no longer fit](lua-reference.md#when-windows-no-longer-fit). Scrolling and Monocle consume the learned bound — the row re-packs, the slot centers ([#677](https://github.com/KiwiCanopy/KiwiDesk/issues/677)); a keyboard or mouse resize clamps at the window's effective minimum, cued with a bounce and a pill ([#933](https://github.com/KiwiCanopy/KiwiDesk/issues/933)). | macOS AX exposes no minimum-size attribute for a foreign window — `NSWindow.minSize` never crosses the process boundary, and a probe-resize plus read-back would be slow synchronous IPC per window that Electron/WebKit apps answer lazily — so the engine learns the bound from its own asks, which is where the latency comes from. yabai and AeroSpace share the identical limitation. | The frame-set is fire-and-forget — `FrameApplier` hands each assigned region to `WindowControl.setFrame` with no read-back — and the engine learns the *effective bound* from its own asks ([#677](https://github.com/KiwiCanopy/KiwiDesk/issues/677)), so a twice-refused target stops being re-issued and the focus ring renders the real frame; the retile tolerance (±2 pt) absorbs small app-side clamping. | Raise that layout's `min_window_size` toward realistic app minimums (its floor then reserves enough room wherever that layout tiles), or give the stubborn app a `float_rules` entry so it never competes for a cell. |
| Learning an app's size bound costs **one visible probe pass** ([#677](https://github.com/KiwiCanopy/KiwiDesk/issues/677)): on a window's first encounter with a refused size, the retile animates toward the full slot, and on a refused shrink the focus ring draws the asked size once. When the ask was issued from a settled state — the common case — the window's unchanged pre-ask size counts as the first observation, so the bound confirms and the residue places about one probe grace (~0.6 s) after the dance settles; otherwise a second, ring-invisible probe runs first, the ring rendering the first refusal's answer. | macOS AX exposes no minimum/maximum-size attribute (the row above), so the only evidence a size is unreachable is having asked and been refused, and one refusal alone could be a transient (a mid-flight cancel, a laggy answer). | `SizeBoundLearner`'s twice-in-a-row confirm ladder: the settled state frame is the answer to the last recorded ask, and a candidate must repeat to become a bound; one comply-then-revoke pair counts as a repeat ([#1049](https://github.com/KiwiCanopy/KiwiDesk/issues/1049)) — an app that *performs* the asked size and then snaps back (the Android emulator holds the ask ~0.4 s) has answered definitively, so the revoke confirms in one dance instead of two. | None needed — the dance self-limits to one visible pass per window and ask (asks are remembered per layout, so each layout pays it once). Once two distinct asks corroborate a bound, a new ask beyond it is answered from the ledger with **no dance at all** ([#1055](https://github.com/KiwiCanopy/KiwiDesk/issues/1055)) — a scrolling resize dances at most through corroboration, never per press, and an evicted ask beyond a still-corroborated bound consumes without re-dancing. The engine sends the corroborating ask itself ([#1439](https://github.com/KiwiCanopy/KiwiDesk/issues/1439)): the moment an entry confirms on an axis nothing corroborates yet, one probe a step past the refused ask goes out in place of the ask the entry already answers — ring-invisible like the second probe — so the pill and Scrolling's re-pack read a corroborated bound about a probe grace after the first confirmation. Otherwise it recurs only when the ledger loses the entry: an invalidation (a genuine resize; a gone window — destroyed or hidden — instead parks its believed entry in a pid-checked tombstone for 30 s, so an AX flap or an unhide re-tiles straight to the learned size without re-dancing, [#1049](https://github.com/KiwiCanopy/KiwiDesk/issues/1049)), an eviction (more distinct asks per axis than the ledger's cap — sized past every real producer), or a **settled** compliance that contradicts the entry (the grid-snap edge, deliberately traded for never pinning a window at a size its app stopped insisting on — a transient compliance the app itself revokes clears nothing). |
| During a **live mouse resize of a slow-redraw app** (JVM apps like Android Studio, Qt apps like Telegram, and at times System Settings), the focus ring trails the cursor in stutters, on drags where fast-redraw apps (Ghostty) track perfectly. This row covers the app-side half only; the in-process half — every applied frame's AX notification resolved by a blocking main-thread round-trip, measured at 42 stalls in ten seconds of held resize, worst 607 ms, against 1 at 134 ms after — is fixed by [#1084](https://github.com/KiwiCanopy/KiwiDesk/issues/1084). | The ring follows the window's *committed* frames — under WindowServer tracking it renders bounds the app has actually drawn, and macOS live-resize only commits a frame when the app redraws — so a slow app's window genuinely trails the pointer, and leading it would detach the ring from what is on screen. | The overlay frame writers take committed geometry (the WS stream, AX echoes, the animation tick for our own motion); no channel carries the pointer's *intended* frame during an app-owned live resize. | None planned — the REMAINING lag is the app's own resize cadence. Before reopening, take two measurements rather than one: the #618 sampler (`CGWindowListCopyWindowInfo` at 200 Hz) for whether the ring detaches from the window's drawn edge, and the `frame clock stalled …ms` lines (#1084) for whether the clock is being serviced at all. A stall line means the cause is ours again and this row does not cover it — which is precisely what a reader of the pre-#1084 version of this row would have concluded wrongly. |
| When you **minimize** a window, its focus ring stays where the window was while macOS shrinks it into the Dock, and disappears the moment the window has left the screen. | macOS gives other apps no signal that a minimize has begun: the Dock animation runs inside WindowServer, and both the window's order-out and `kAXWindowMiniaturizedNotification` arrive only once it ends — measured 2026-10-03 on macOS 27, the ring gone 13 ms after the window. Guessing the start from the window's first moved frames would hide the ring on an ordinary drag too. | The ring follows WindowServer's own events for its window ([#285](https://github.com/KiwiCanopy/KiwiDesk/issues/285)), and the minimize animation is not one of them. | None planned; a future macOS that reports the animation's start would let the ring leave with it. |
| A learned bound can go **stale in one narrow case**: an app whose size constraint *lifts* without the window resizing (no pane change, no user resize) keeps its learned bound until something re-asks past it, so the window can rest smaller than the app would now allow; an un-forced retile answers asks beyond a *corroborated* bound from the ledger ([#1055](https://github.com/KiwiCanopy/KiwiDesk/issues/1055)), so the lift is discovered only by an explicit apply (which probes past corroborated bounds) or a genuine resize of the window. | AX has no notification for a constraint change, re-probing on a timer would reintroduce the visible dance the row above bounds, and every real observed case (System Settings switching panes) resizes the window, which invalidates the ledger. | The ledger invalidates on any genuine (non-echo) resize and migrates on rekey; a gone window (destroy, hide) parks its believed entry in a pid-checked 30 s tombstone, revived on the same window's re-add ([#1049](https://github.com/KiwiCanopy/KiwiDesk/issues/1049), `SizeBoundReviveTests`); a **settled** compliance with a contradicting ask also clears the axis — only a settled read may, since a raw echo's compliance can be the transient half of a comply-then-snap-back (`SizeBoundLearnerTests`, `SizeBoundTransientComplianceTests`). | Resize the window by hand (any genuine resize re-probes), or re-apply the layout — an explicit apply forces a re-issue, and since [#1055](https://github.com/KiwiCanopy/KiwiDesk/issues/1055) it also probes past a corroborated bound, so it is a reliable clear. |
| In stack, when the master zone lines up *along* the split axis (e.g. horizontal masters beside a right stack), the masters' individual shares can't be resized: that axis always moves the split, and the other axis beeps. | The split ratio owns its whole axis — giving the same keypress two meanings (split vs weight) by focus zone would make "grow" unpredictable at the boundary. | One knob per axis per arrangement ([#222](https://github.com/KiwiCanopy/KiwiDesk/issues/222)); weights live on a zone's own orientation axis by construction. | Pick the orthogonal (vertical) master orientation — since the 2026-07-16 default flip the standard side-by-side arrangement sits *inside* this limitation once `master_count` exceeds one — or put the windows that need individual shares in the stack zone. |
| With a leading stack and parallel master orientation, a master zone's overflow takes the array-earliest masters, at the slot farthest from the stack seam, instead of the latest. | Mirroring the master render order keeps the promote/demote boundary beside the stack seam; which seniority subset overflows matters less than keeping that boundary in place. | `StackLayout.mirrorsMasterZone` reverses the master render order before the zone's overflow is taken ([#313](https://github.com/KiwiCanopy/KiwiDesk/issues/313)). | Use a trailing stack (`right`/`bottom`) or an orthogonal master orientation if the subset distinction matters. See [The master zone fills from the stack seam](design-decisions.md#layout-and-resize-behavior). |
| The app glyph style offers the app's own icon or a monochrome symbol — never the system's **Dark**, **Clear**, or **Tinted** icon looks as distinct in-app choices. | A synthesized tinted mode (a luminance ramp over the flattened bitmap) cannot match Apple's plate-plus-glyph regeneration, and the system-wide Icon & widget style already tints the app icons KiwiDesk shows. | macOS exposes no public API that hands an app another app's (or even its own) styled icon rendering or its icon layers — Apple DTS calls it unsupported ([#294](https://github.com/KiwiCanopy/KiwiDesk/issues/294)). | None planned: set the look in System Settings' Icon & widget style, which the app's own icon follows. |
| While window management is paused (no Accessibility permission), the read-only shortcuts panel shows base `gui.json` bindings *without* the active profile's sparse keybinding override applied. | The panel is a "defined, not live right now" glance while paused, a profile that overrides `layers` and not only tiling is rare, and reading the authored base avoids the empty-live-space-list that would otherwise misfile every space shortcut into Custom. | Without AX the live resolved snapshot (`liveKeybindingSnapshot`) is nil, so the paused path reads `persistedGuiConfig()` (authored `gui.json`) directly instead of resolving base⊕profile ([#326](https://github.com/KiwiCanopy/KiwiDesk/issues/326)). | Grant Accessibility — the live resolved snapshot then drives the panel. The divergence exists only while paused *and* only for a profile carrying a keybinding override. |
| The open shortcuts panel re-reads its sheet when you *switch layers*, but not when a config **reload** or profile **apply** rebinds the *currently-active* layer without changing which layer is active — the open sheet keeps its now-stale bindings until the next layer switch or reopen. | The sheet is read on open and on each layer switch; re-binding an open glance surface to every live config change would re-flow its layout under the reader's eyes. | The re-read hangs off the `layer_change` event, which `KeybindingManager.onLayerChange` fires only when the active layer *changes*, not when the active layer's *bindings* change ([#603](https://github.com/KiwiCanopy/KiwiDesk/issues/603)). | Reopen the panel (⌃⌥K) to see the current bindings; the divergence exists only while it was left open *across* a reload/apply that touched the active layer. |
| A shortcut on a keypad key that prints a character shows the **same glyph** as the main-block key printing it — `⌃⌥` + keypad `.` and `⌃⌥.` both read `⌃⌥.` in the recorder, the Shortcuts panel and the menu. | The two are different bindings and only their drawn glyph collides — macOS offers no keypad-distinguishing glyph to borrow, and an English `Num` prefix inside Core would be neither localizable nor Apple-native (#1074). Keypad **Clear** prints nothing, so it takes a fixed `⌧`. | `ComboSymbols.keyGlyph` resolves a printing key through the active layout, which answers with the character and not with which physical key produced it. | Bind the keypad key you want and read the row you created; conflict detection treats the two as distinct, so neither shadows the other. |
| **Adopt into Visual Editor…** keeps custom Lua live by commenting only the *managed* statements, but its statement classifier inherits the token scanner's per-line blind spots: a foreign construct split across physical lines (`app_rules\n= {…}`) or reached through an aliased receiver (`local K = KiwiDesk; K.bind(…)`) is kept live, and a managed token mentioned only inside a *string* in otherwise-custom code forces the whole file to the full-comment fallback (silencing that file's hooks). | Token scanning, not full Lua parsing, is the one detector shared by ownership and adoption, and it fails safe: any structural anomaly, or a foreign token the final `hasForeignCode` re-check still sees, reverts to commenting everything, and a live `set_*` left uncommented is benign (it doesn't trip `hasForeignCode`, and `gui.json`/profile settings are applied wholesale after init.lua, overwriting it). | The selective pass (`ManagedConfig+Adopt.swift`) segments statements by bracket/`function`-`end` depth and classifies each by its head line; the foreign net (`hasForeignCode`) and the classifier both scan per line, inheriting `lineMatchesToken`'s limitations ([#355](https://github.com/KiwiCanopy/KiwiDesk/issues/355)). | The original is always preserved as the commented backup — un-comment or restructure the affected statement by hand. Writing foreign calls one-per-line (the conventional style) avoids the split-token case. |
| In the track layout, when more tracks exist than fit side by side at `min_window_size`, the fitting prefix tiles and every surplus track merges into one far-edge **overflow track**, laid out like every track ([When windows no longer fit](lua-reference.md#when-windows-no-longer-fit)). | The fitting tracks stay tiled and the surplus collects into a single track, which overflows like any track. | The overflow track is the cap-merge with the cap set to the geometric fit count (`TrackLayout.fitCap` + `counts(cap:)`), laid out like every track; a fully-degenerate span still falls back to the whole-region `OverlapStack.frames` ([#192](https://github.com/KiwiCanopy/KiwiDesk/issues/192)). | Widen the screen or raise nothing — it is read-time: the overflow track appears and grows as the fit boundary moves. |
| `reload_config` (and re-issuing `set_mode(space, "track")`) reseeds a track space's partition to one window per track, dropping a hand-merged arrangement and its track weights. A reload also drops the in-track window shares (`stackWeights`), since it passes every Space through a layout change, which resets them with the ratios ([#2541](https://github.com/KiwiCanopy/KiwiDesk/issues/2541)). | Reloading re-runs the declarative config, whose `set_mode` is a statement of the space's *declared* default arrangement, so re-applying it resets runtime topology as it re-centers a scrolling viewport; a same-session **wake/unlock** restore is involuntary and *preserves* the partition (carried in the state snapshot). | The break markers/track weights are session-scoped runtime state ([#128](https://github.com/KiwiCanopy/KiwiDesk/issues/128)), the `scrollRest` precedent; an explicit `set_mode` re-apply reseeds. | Rebuild the arrangement after a reload (a few `move_to_track` presses); the wake/unlock path already survives it. |
| `track.swap` refuses a swap that would touch the **overflow track** while it folds two or more marker-tracks together — under a fixed limit (`auto_tracks` off, as many marker-tracks as `limit` or more) *or* a geometric fold on a screen too narrow for the tracks at `min_window_size`. | The folded slot is a read-time merge over the marker partition whose slices have no marker identity, so exchanging them would re-derive a *different* composition after the swap (windows leaking between visible tracks), and rewriting markers to pin the view would destroy the grandfathered partition. | The guard gauges the fold against the render's own effective cap — the fixed limit AND the geometric fit (`TrackLayout.overflowCap` / `geometricCap`, shared with the layout math) — and rejects only a swap whose own or target track is the folded slot; two normal tracks still swap ([#182](https://github.com/KiwiCanopy/KiwiDesk/issues/182) review, widened by [#198](https://github.com/KiwiCanopy/KiwiDesk/issues/198)). | Raise the track limit, turn Auto track limit on, or widen the screen, then swap; `move_to_track` still works under the merge. |
| A floating window parked *exactly* on a tiled slot (what a float toggle leaves behind) can't be reached by directional `focus` — and navigating *out* of it skips the tile it covers. | Directional navigation is center-to-center: two windows sharing one center have zero forward offset, so no direction points from one at the other. | `Navigation.neighbor` requires a positive forward offset between centers; the float tier of the two-tier `focus` search ([#488](https://github.com/KiwiCanopy/KiwiDesk/issues/488)) navigates floats by live frame, which a coincident park degenerates. | Click it, cycle to it, or nudge it off the slot; distinct-center floats are reachable since #488's two-tier search. |
| A lone window left behind at quit lands in a quarter-screen top-left grid cell instead of keeping its size centered. | The quit grid's dimension formula is floored at 2×2 ([#197](https://github.com/KiwiCanopy/KiwiDesk/issues/197) spec), so one placement rule reads predictably for every window count. | `QuitGridLayout.dimension(for:targetDepth:)` clamps to 2…4; teardown placement is one-shot, with no live manager to refine it afterwards. | Future `quit.layout` strategies (center, columns, …) slot into the same enum seam; until then, resize the window after quit. |
| Very large window sets exceed the quit grid's density target: past 4×4 the grid stops growing and cells keep cascading deeper, however high `quit.grid_target_depth` is set. | The 4×4 cap is a teardown safety boundary ([#281](https://github.com/KiwiCanopy/KiwiDesk/issues/281)) — it interacts with minimum window size, cascade reachability and screen geometry, and no live manager remains after quit to correct an unreachable pile — and the density target only moves the grid's growth thresholds. | `QuitGridLayout.maxDimension` is a constant; the target (`quit.set_grid_target_depth`, default 5, range 1–20) feeds only the growth thresholds. | Raising the cap would need a separate architecture change deriving a safe per-screen limit; until then the cascade keeps every title bar reachable via the pinned offsets. |
| The focus ring can be low-contrast against — or visually confusable with — window content that shares its green hue (a green terminal theme, an editor's build-success green, git-diff additions). | Overlays paint over arbitrary content, so no *static* hex can guarantee contrast against every window: the ring's bright green `#4A9816` clears 3:1 on near-white and near-black, the 5px stroke lets shape aid legibility where hue contrast is weak, and green is the brand-identity choice (the ring reads as "kiwi"). | The overlay color is a fixed value with no per-window content sampling, which is out of scope for the brand convergence ([#439](https://github.com/KiwiCanopy/KiwiDesk/issues/439)). | Recolor the ring (`border.set_focused_color`) if your work lives in green-heavy apps; a content-sampling signal is a possible future spike. |
| A **rapid** keyboard resize of a floating window can under-accumulate between AX echoes wherever no animation is in flight: with resize animation off, under system **Reduce Motion**, and in the brief window between an animation settling and its echo arriving. A second press landing before the first one's echo re-asks the same target instead of adding to it, so it is swallowed. | A commanded frame stored here must die on a schedule nothing can extend — the animation target at settle, [#1090](https://github.com/KiwiCanopy/KiwiDesk/issues/1090)'s glide record at the start of the next press — since a record every *press* could read would be re-armed by every press, and an app that silently refuses every ask would bank commanded growth without ceiling (the #1057 class, and the reason the #881 instant stamp was refused as this base); re-basing a press on the echo-fed frame is self-correcting, the loss at most one echo's lag per press, and a press issued from rest is always exact. [#1056](https://github.com/KiwiCanopy/KiwiDesk/issues/1056) closed #129's mid-animation case, and the **held** case — sharper under [#1082](https://github.com/KiwiCanopy/KiwiDesk/issues/1082)'s per-frame glide, measured at 29% of the asked travel — is fixed by [#1090](https://github.com/KiwiCanopy/KiwiDesk/issues/1090), leaving the per-press residue. | `resizeFloating` bases on `AnimationEngine.commandedFrame(window:includingHeldGlide:)`, else the echo-fed state frame; the animation target is nil at settle and absent entirely under Reduce Motion, and the glide record is withheld from a press by that argument ([#129](https://github.com/KiwiCanopy/KiwiDesk/issues/129), [#1056](https://github.com/KiwiCanopy/KiwiDesk/issues/1056), [#1090](https://github.com/KiwiCanopy/KiwiDesk/issues/1090); `FloatResizeAccumulationTests` pins the press arms as a ruling, `FloatGlideAccumulationTests` the held case that is now fixed). | Press once more if a rapid burst comes up short — each settled press is exact. **Holding** the chord is exact in every configuration, Reduce Motion included. |
| Growing a floating window and then shrinking it back does not always return it to exactly where it started — but only on the one step that first brings it into contact with a screen edge or a bar, and never by more than half a step. | A keyboard float resize splits its delta between both edges and pins an edge against the boundary ([#1091](https://github.com/KiwiCanopy/KiwiDesk/issues/1091)), so a side with less room than half a step has its share capped and the remainder spilled to the other, which pins it, and the following shrink comes entirely off the free side; every *steady* state of a window that takes the size round-trips exactly, and remembering which way the last grow went would be state invalidated by every move, mode change and screen change, for at most half a step. | `FloatResize.resized` caps each side by the room it has and spills the remainder (`FloatSymmetricResizeTests` ▸ `The step into contact spills, and costs half a step`, which sweeps every offset that makes contact on one press and holds the residue inside half a step across all of them). | Nudge the window back with a move shortcut, or ignore it — at the default step it is under 25 pt, once, on the press that reaches the edge. |
| Cross-screen float residues, all pointer- or loss-shaped: a floating window dropped via the **Space-Bar spring** onto a space shown on another screen stays exactly where the pointer released it (it does not teleport to that screen); a space relocation landing **mid-drag** skips the float under the pointer entirely (it can restore to the old screen on a later activation); and a parked float whose **removed** screen's space never re-resolves elsewhere restores to wherever the OS relocated it — when the space does re-resolve (the common re-dock), the float is delivered to the new screen at a main-relative guess of its old position. (Mirror case: a space that first *gains* a screen at runtime is a first assignment, not a relocation, so floats parked at the main-screen fallback stay main-anchored until moved.) Delivery may **flicker** once on a cross-screen move — instant placement, a macOS screen-handoff re-clamp, then the retry winning. | Every space-relocation path (window moves, `move/pin_space_to_display`, profile applies, screen re-dock, config reload, space-delete rehome) re-anchors floats ([#449](https://github.com/KiwiCanopy/KiwiDesk/issues/449) / [#444](https://github.com/KiwiCanopy/KiwiDesk/issues/444)), but the spring drop and a hand drop on another screen ([#1686](https://github.com/KiwiCanopy/KiwiDesk/issues/1686)) are pointer-owned placements the user chose, a dead screen leaves no source bounds to translate from, and the delivery rides the stash restore, which re-issues an instant placement when the window lands elsewhere. | Resize / mouse-resize / border math resolve the space's own screen through `TilingEngine.screen(for:in:)` / `screen(containing:)`; `KiwiCore.reanchorFloat` seeds the translated frame as the stash original and `restoreStashed` delivers it; the spring path (`springSwitchSpace`) performs no re-anchor, and `restoreStashed` consumes a capture whose screen is gone. | Move the float with `move_to_space` (which re-anchors), or just drag it — a user placement always wins. |
| On a Space with nothing to focus, KiwiDesk makes **Finder** the app in front: its menus show, and ⌘Tab lists it first. Choosing Finder itself with ⌘Tab then does nothing, even with a Finder window on another Space. Where KiwiDesk has to activate Finder for this, a hidden Finder window may take what you type. Where no Finder window is on screen, it may do nothing instead, and the app you left keeps the keyboard until the next click. | The desktop belongs to Finder, and macOS has no public API that focuses it. Activating Finder can switch to a Desktop that holds one of its windows. macOS reports nothing when ⌘Tab chooses the app that is already in front. | `KiwiCore.focusDesktop`; the activation stands down through `AXHelper.activationStaysHere`, which also counts hidden helper windows of Finder's ([#446](https://github.com/KiwiCanopy/KiwiDesk/issues/446), [#463](https://github.com/KiwiCanopy/KiwiDesk/issues/463), [#3848](https://github.com/KiwiCanopy/KiwiDesk/issues/3848)). | ⌘Tab goes back to the app you left; a click on the wallpaper focuses the desktop. To reach a Finder window on another Space, click Finder in the Dock, focus that Space or click the window in a bar. |
| A space switch's ~300 ms settle re-raises the target once when the pre-switch app is still frontmost — so a **cmd-tab back to that same app within 300 ms** of switching can be re-raised over (macOS's MRU order puts exactly that app first). Also skipped: a dropped *window*-level raise inside an already-frontmost app, and a dropped handoff detected while a sticky traveler holds cross-app focus. | The detector cannot distinguish "the cooperative `activate()` never landed" from "it landed and the user immediately returned" — both leave the pre-switch app frontmost with the anchor's app behind — and narrowing to exactly that signature means no *other* click, cmd-tab, or command is ever fought. | `reassertSwitchFocus` (`KiwiCore+SpaceFocusHandoff.swift`) compares the settle-time frontmost pid against a capture taken before the switch (`frontmostPIDProvider` seam) and the focus anchor's pid; fires at most once per switch ([#463](https://github.com/KiwiCanopy/KiwiDesk/issues/463)). | Cmd-tab again (the re-raise never repeats), or wait out the 300 ms settle before switching apps. |
| Clicking a window within **~1 s of moving it** to another space *without* follow does not switch to that space — that one focus report is dropped; recovery is the next focus *report* — after ~1 s a click on it follows normally, and if the window silently kept OS key focus (so a re-click emits no report), focusing another window and coming back does. `move_to_space_and_follow` is unaffected. | Inside that second a genuine click is indistinguishable from the dropped-raise re-report — when the OS quietly drops the no-follow move's origin-refocus raise (#463's cooperative activate), the moved window keeps key focus and its app re-reports it AX-focused, and following that would teleport the user to the space (or screen) the move chose not to visit — and the ~1 s covers lazy Electron/WebKit re-reports that trail by several hundred ms. | `MoveIntentLatch` stamps every no-follow `moveWindow`; `scheduleFocusFollow` drops reports for latched ids, age-bounded like the sibling-report distrust. A companion move settle re-raises the origin's focus once when the drop is provable ([#482](https://github.com/KiwiCanopy/KiwiDesk/issues/482) / [#483](https://github.com/KiwiCanopy/KiwiDesk/issues/483)). | Focus another window and back (or click the moved window again after ~1 s), or use `move_to_space_and_follow` when you mean to go. |
| A window closed *while its macOS Desktop is off-screen* and its app keeps running is reported `closed` only at the next reading of the Desktops — the next Desktop switch, or up to about five seconds later while any window is away — after the `vanished` it already sent; and on a Mac where the per-Desktop window list cannot be read, the reason falls back to a timer that can call a fast app's departure `closed`. | The WindowServer is asked which Desktop hosts a window at a destroy ([#1146](https://github.com/KiwiCanopy/KiwiDesk/issues/1146)), a window that dies while away sends nothing KiwiDesk can hear, so the corrective `closed` waits for the ledger's next census, which is bounded, not live. | `KiwiCore.handleWindowGone` reads the compositor through `DesktopMemory.readWindowSpace` against one topology reading and `WindowGoneReason.classify` decides from that presence; the away ledger is re-read against one `DesktopCensus` at the Desktop settle and on the 5 s `awayCensus` task (`GoneReasonEventTests`, `AwayLedgerTests`); without the symbol the settle timer stands (`LifecycleReasonTests`). | Consumers filtering on `closed` now hear about it a beat late; the [sketchybar recipe](https://github.com/KiwiCanopy/KiwiDesk/blob/main/docs/recipes/sketchybar.md) re-query on `desktop_change` remains the safe shape. |
| Dragging a floating window shows no drag ghost and no snap zone, and dropping it over a tiled slot does nothing — in every layout mode, though a drop on another screen moves it into that screen's Space ([#1686](https://github.com/KiwiCanopy/KiwiDesk/issues/1686)). | A floating window has no tile slot, so there is no home slot for a ghost to preview and no swap a drop could perform; an opt-in toggle (`drag.ghost.show_for_floating`) is a no-op for the same reason ([#161](https://github.com/KiwiCanopy/KiwiDesk/issues/161)), and the reports of drag visuals on floating windows were [#160](https://github.com/KiwiCanopy/KiwiDesk/issues/160) — float state silently reverting to tiled on reopen. | Layout algorithms run over the flat array of *tiled* windows only; floating windows are filtered out before slot computation, so no slot geometry exists for them. | `make_tiled` returns a window you floated to the grid; drag visuals resume immediately. |
| A floating window is kept above the tiled plane by re-raising it (`kAXRaiseAction`) whenever focus lands on a tiled window — above the *other* tiles, never above the window you focused: a quiet raise cannot lift a window over the frontmost app's key window, so a float overlapping the focused window sits under it until you focus the float ([#2284](https://github.com/KiwiCanopy/KiwiDesk/issues/2284)). AX couples a raise with app activation, so the raised float's app briefly activates and steals focus, and focus and the active ring are handed back to the window you actually reached; for a moment during that handoff the float holds keyboard focus. On rapid focus changes across apps a float can still settle a notch out of place, or briefly not on top at all — but only where a raise lands after KiwiDesk has stopped waiting for it, and a float left behind is never retried on the spot. | AX is the only *public* way to reorder a foreign window's z-order and cannot separate "raise" from "activate" or make the activation synchronous, so each app performs the raise and the activation it is coupled to on its own schedule, and the AX call returns when the app has *accepted* the raise and not when it has performed it ([#684](https://github.com/KiwiCanopy/KiwiDesk/issues/684)). Pinning the float's window-server *level* can only be written for windows your own connection owns — foreign windows need code injected into `Dock.app` via a scripting addition (SIP disabled), which KiwiDesk will not require (§5, and the SIP-blocked list below) — and an own-connection `SLSSetWindowLevel` fast path was built, measured to level only KiwiDesk's *own* windows, and removed. | The raise + focus handoff is `raiseFloatsAbove` / `raiseFloatsAndSticky` (generation-guarded, so a stale sequence cannot steal focus back); the raised floats — and the overflow-pile members a cascade restore re-raises ([#425](https://github.com/KiwiCanopy/KiwiDesk/issues/425)) — are stamped in the shared `zOrderRaiseEchoes` ledger within `zOrderRaiseEchoWindow` so their focus echoes revert to the real focus instead of moving the ring onto that window ([#418](https://github.com/KiwiCanopy/KiwiDesk/issues/418)) — a click that reached a stamped window escapes that revert on click provenance ([#687](https://github.com/KiwiCanopy/KiwiDesk/issues/687)), so a deliberate *clickless* focus of one (cmd-tab, app-driven) inside the ~1 s echo window can be eaten; `ZOrderDrain` reads the WindowServer's real stacking between raises and owns the per-raise verification and the budget it stops checking at (`landingLimit` per window, and per sequence whatever `ZOrderDrain.Policy` the caller names — `.restore` on this path), a missed landing left to the next restore. | Re-raise on focus is the shipping behavior; the transient activation settles on the handoff. A float left a notch out of place is re-raised by the next focus change onto a tiled window. Foreign-window level pinning is filed as a SIP-blocked item (needs the injected scripting addition), the only way to make the stacking deterministic. |
| When the private WindowServer event stream is unavailable (its symbols are absent or a lookup failed), the on-window sticky mark can be briefly obscured by its own window after a *re-click on the already-focused* window, until the next retile re-asserts it. Every genuine focus *change* still re-stacks the mark immediately. | A re-click on the focused window fires no AX focus event while macOS still raises the window above its mark, so the WindowServer `.reorder` notification is the *only* signal for that gesture and AX cannot observe a same-window re-raise. | The mark re-asserts its z-order from `BorderManager`'s `onWindowReordered` tee, fed by the SkyLight event stream both the ring and the mark ride; its public fallback (the AX move/resize echoes driving `follow`) covers frame-following but cannot cover a focus-less re-raise ([#414](https://github.com/KiwiCanopy/KiwiDesk/issues/414)). | None needed while the WS stream is available (the shipping case); when it isn't, focus another window and back, which re-asserts via AX. |
| A window KiwiDesk *ignores* — Ghostty's quick terminal or any user `ignore_rules` app — can sit under a bar on any edge with part of it (on a top bar: the title bar, its grab handle) hidden, and is never pushed clear the way a tracked floating window is. The bar being invisible over it is the visible symptom. | The bar clamp reaches only windows KiwiDesk *tracks*, and an ignored window is outside management entirely — no tracking, no events, no frame assertion — so clamping it would mean tracking it; user-configurable ignore rules ([#176](https://github.com/KiwiCanopy/KiwiDesk/issues/176)) widen the set of windows this applies to. | Ignored windows are filtered before any state or layout (`FloatDetection.shouldIgnore`); the clamp (`clampFloatsClearOfBars`, a top bar only, [#3163](https://github.com/KiwiCanopy/KiwiDesk/issues/3163)) runs over tracked floats only ([#242](https://github.com/KiwiCanopy/KiwiDesk/issues/242)). KiwiDesk's Settings window is tiled like any other window ([#678](https://github.com/KiwiCanopy/KiwiDesk/issues/678) item 18), so a tiled slot already excludes the bar strip; its panels and borders stay ignored by `EventLoop.shouldIgnoreOwnWindow` ([#177](https://github.com/KiwiCanopy/KiwiDesk/issues/177)), and its floating chrome windows (the tour, Config Issues, update alerts) are tracked floats the clamp does reach. | Move the ignored app's window by hand, remove its rule, or don't run a bar over it. |
| On quit, the window you were last working in is placed in the LAST slot of its grid cell and ends up in front of that cell's pile. In a grid whose window count does not fill the cells evenly, its cell is not the last cell, so a later cell's windows are raised after it; they never overlap it, unless a very deep pile cascades out of its own cell. | AX's quiet raise (`kAXRaiseAction` without activation) cannot lift any window above the frontmost app's key window — measured on device, 0 of 7 windows displaced over 600 ms — and activating that app is the one thing a teardown must not do, so the grid places that window where being in front is correct ([#688](https://github.com/KiwiCanopy/KiwiDesk/issues/688)). | The restack is the last thing that runs before management stops, so no later pass diffs it against reality; `WindowGather.collect` moves the id `trustedFrontmostFocusedWindowID()` resolves to the end of its screen's list — last in the list is last in its cell's cascade, the slot `QuitGridLayout.raiseOrder` raises last — and `KiwiCore+TeardownRaise` leaves that same id out of the circle; the measurement is on `raiseFloor` ([#684](https://github.com/KiwiCanopy/KiwiDesk/issues/684)), and `GatherWindowsFrontmostTests` pins the slot. | None needed for the common case. It does not arise when the frontmost app has no window in the grid. KiwiDesk's own Settings window stopped being an exception when it began tiling ([#678](https://github.com/KiwiCanopy/KiwiDesk/issues/678) item 18): quitting from it places it last like any other window. |
| Dismissing an ignored panel (Ghostty's quick terminal) suppresses one **clickless** focus report to the app's main window. Normally that is the spurious post-dismiss report; but if the panel closes *without* re-reporting the main window, the next genuine clickless focus of that window (cmd-tab, app-driven) is eaten once instead — and because the distrust survives reports for other apps through a ~1 s dismissal grace ([#951](https://github.com/KiwiCanopy/KiwiDesk/issues/951)), focusing elsewhere first clears it only once the grace has expired. A **click** on the main window is always honored: click provenance escapes the distrust and clears it ([#687](https://github.com/KiwiCanopy/KiwiDesk/issues/687)). | The panel is untracked, so KiwiDesk can only flag "an ignored panel was active" and consume the app's next clickless focus — it cannot tell the dismiss re-report from a genuine one (the on-screen [#21](https://github.com/KiwiCanopy/KiwiDesk/issues/21) distrust, extended across the dismiss transition in [#244](https://github.com/KiwiCanopy/KiwiDesk/issues/244)) — and the grace exists because the stale re-report was measured landing 125–200 ms after the user's click on another window ([Design Decisions ▸ An ignored panel's dismissal is a race](design-decisions.md#an-ignored-panels-dismissal-is-a-race-provenance-ends-it)). | The distrust is armed when the event loop filters the panel's own focus report; `shouldConsumeIgnoredPanelReport` (`KiwiCore+IgnoredPanel.swift`) owns the consume, the click-provenance escape, and the grace deadline (`IgnoredPanelGraceTests`). | Click the window you want — a click always wins. A suppressed cmd-tab needs one more press, and the grace expires on its own within ~1 s. |
| A menu-bar app's panel that KiwiDesk ignores only because the app shows no Dock icon — one macOS does not report as a system dialog — is taken in as a floating window if KiwiDesk reads the app while it shows a Dock icon, as it does with its Settings open ([#4082](https://github.com/KiwiCanopy/KiwiDesk/issues/4082)). It is let go again, and put back on screen if it was parked, at KiwiDesk's next reading of the app after the Dock icon goes, which the icon's going does not itself start. | For such a panel the missing Dock icon is the only sign that it is not an ordinary floating palette, which a Dock-icon app's must stay managed as; ignoring both would leave the palette with no way back. | `FloatDetection.shouldIgnore` asks the activation policy for every raised panel but a buttonless `AXSystemDialog` (`SystemDialogEscapeTests`); an ignored reading of a tracked window owes one more, which releases it (`RaisedDialogReleaseTests`, `LetGoWindowTests`). | Add the app to `ignore_rules`, which leaves all its windows unmanaged, its Settings included. |
| An app added to `ignore_rules` while it is hidden, or while its window is on another macOS Desktop, keeps any window KiwiDesk had parked in the corner there ([#4082](https://github.com/KiwiCanopy/KiwiDesk/issues/4082)). | KiwiDesk puts a window back as it lets go of it, and it holds only the windows it can currently read; a hidden app's and another Desktop's have already left that set. | `EventLoop.detach(pid:as:)` reports each registered window to `KiwiCore.putBackLetGoWindow` ahead of dropping its element (`LetGoWindowTests`). | Show the app and its Desktop before adding the rule, or drag the window back by its visible edge. |
| An auto-ignored command bar whose window rides **at or above the main-menu window level** (some launchers raise their bar to cover native-fullscreen apps) escapes the *transient* focus-distrust while it is up: a focus-follow can act on the app's stale main-window report during that moment. The bar itself is still never managed. | The visible-ignored-panel scan counts only the raised **panel band** (above normal, below the main-menu level), since an accessory app's permanent `NSStatusItem` window sits at the status level and a wallpaper utility's backdrop below normal, and counting either would latch the distrust *forever* and kill focus-follow for every menu-bar app's managed windows; a band miss fails toward the pre-[#448](https://github.com/KiwiCanopy/KiwiDesk/issues/448) status quo, transiently. | `FloatDetection.isPanelBandLayer` bounds the `hasVisibleIgnoredPanel` scan; the track/reconcile ignore gate is keyed by AX-tracked windows (status items and backdrops never are) and carries no band. | None needed in practice — the moment passes with the bar; `ignore_rules` remains the whole-app hatch for a chronically misbehaving launcher. |
| A layout schematic never draws your actual windows or their arrangement: in Layout Defaults it simulates a window count **you** choose on the preview's slider, and a mount with no slider beside it — the preset preview sheet ([#859](https://github.com/KiwiCanopy/KiwiDesk/issues/859)) — draws a fixed stand-in count instead. Where a rule of the layout is a function of your *screen* (how many windows fit in one track, how many tracks fit across the screen, how many cells an auto-sized grid gets), the drawing answers with a fixed stand-in number, not with your screen. Monocle's diagram shows its focus-cycle navigation model, not tiling geometry (it has none). | The schematics answer "what does this value look like" from the *staged config* alone — a faithful desktop simulation would need live window state (an AX read) and the live-apply coupling #123 rejects — and a mini-canvas has neither your screen nor your minimum window size, so the preview keeps the engine's *rule* and substitutes only the *number*, which is what lets it teach fill-then-spill at all (#678 turn 10, #708; the ruling is in [design decisions](design-decisions.md)). | The schematics are pure SwiftUI over the config model (`LayoutSchematicKit`), by the #123 never-live-apply principle; the count is view state, never saved, and reset when you leave Layout Defaults, and each substituted screen quantity is a named constant in `LayoutSchematicStandIns`. | None needed — the preview is for judging values pre-Save; Save and observe the real windows ([#125](https://github.com/KiwiCanopy/KiwiDesk/issues/125)). The preset sheet's claim is narrower on purpose and needs none: it answers *which layout each Space opens in*, never what your desktop will measure. |
| At deep BSP splits under extreme ratios, the screen-midpoint side rule can misread which side a "grow" acts on. | Mouse parity is the spec: keyboard matches the mouse's midpoint reading exactly, warts included, so the two never diverge. | The sign is inferred from the focused window's screen-midpoint side (`BspSplit.side`), shared with the mouse for parity. | **Shipped**: the [`track` layout (#128)](https://github.com/KiwiCanopy/KiwiDesk/issues/128) gives each resize one true target; within BSP the parity is intentional ([#122](https://github.com/KiwiCanopy/KiwiDesk/issues/122)). |
| When a scrolling focus move merely *reveals* a stationary window — the target already sits at its final frame, pinned at the top screen border (macOS's own wall) or at an edge walled by a neighboring screen ([#878](https://github.com/KiwiCanopy/KiwiDesk/issues/878)) — keystrokes still reach the previously focused app until the pan settles (one animation length, 50–1000 ms). A move whose target itself changes frame — sliding in from an open edge's void, or traveling to its seat under a `start`/`center`/`end` anchor — and the handoff after closing a window raise immediately, so only stationary reveals have the delay. A *clickless* refocus (cmd-tab, an in-app window switch) of a window KiwiDesk raised within the last second, while focus has already moved to another window in the same scrolling space, is read as KiwiDesk's own echo: keystrokes go to the window you switched to, but the ring, the pan and the pointer stay on that other window until the next focus event. In every layout, the same clickless refocus inside that second is honored but treated as KiwiDesk's own echo — no pointer warp under *mouse follows focus*, no float re-raise above it, and no return of a VoiceOver-start focus steal onto it — again until the next focus event. A click escapes on its own provenance ([#687](https://github.com/KiwiCanopy/KiwiDesk/issues/687)). | Raising a pinned-behind row first pops it over the whole screen before the slide starts ([#143](https://github.com/KiwiCanopy/KiwiDesk/issues/143)), so only the stationary reveals are deferred; echo provenance ([#152](https://github.com/KiwiCanopy/KiwiDesk/issues/152)) tells KiwiDesk's own raise echoes apart from user focus, and lazy apps report a raise's focus twice with the duplicate landing after the user's next fast step, so the echo classification holds for a full second ([#887](https://github.com/KiwiCanopy/KiwiDesk/issues/887)) and the window focus has already moved to wins the tie ([design decisions](design-decisions.md#raise-echo-revert-state-only-and-a-click-is-provenance)). Normal for scroll-style window managers. | AppKit keyboard status only moves with the real AX raise, and the deferred raise waits on the animation-settle signal (shared with the z-order restore). | Global Carbon hotkeys are unaffected (they reach KiwiDesk regardless of the key app); `animations.set_on_scrolling(false)` disables the slide and restores instant transfer. |
| Within ~1 s of KiwiDesk raising one of an app's windows, a *clickless* focus (cmd-tab, an in-app window cycle) of a **sibling** window of the same app that sits on a hidden space or on another screen is distrusted for the rest of that second — KiwiDesk keeps and re-asserts the window you were on — while a click on the sibling is always honored, and so is the sibling's report when the window you were on sits on a Desktop no screen is showing, since re-asserting it would switch Desktops ([#1345](https://github.com/KiwiCanopy/KiwiDesk/issues/1345)). | Raising a window activates its app, and lazy apps (Electron-class) then re-report their *old* window as focused — same app, different window — which would yank you to that window's space or screen; inside that second the two reports have one shape, a sibling raised *after* the reported window is the only discriminator, and a click is provenance no re-report can forge ([design decisions](design-decisions.md#raise-echo-revert-state-only-and-a-click-is-provenance)). | `siblingRaiseOutranks`, `distrustsSiblingSpace` and `recentClickInside` in `KiwiCore+FocusDistrust.swift`, over `selfRaiseStamps`, read through `selfRaiseStamp(_:now:)`'s one-second bound ([#465](https://github.com/KiwiCanopy/KiwiDesk/issues/465), [#496](https://github.com/KiwiCanopy/KiwiDesk/issues/496), [#887](https://github.com/KiwiCanopy/KiwiDesk/issues/887); `ActivationReReportTests`). | Click the sibling, or switch to it again once the second has passed. |
| A window KiwiDesk moved less than two seconds ago that then reports focus **without a click** — cmd-tab, or the app focusing itself — is bounced in the **scrolling** Space you are on, whether the pan left it on screen or off, and so is the window a focus command stepped off less than two seconds ago; anywhere else — the corner a hidden Space's windows are parked in, a scrolling Space you are not on, monocle's park — only a window placed past the edge that refused it by position is. Bounced means the app comes forward for an instant and focus snaps back to the window you were on; the row does not pan, the focus ring does not move, and the pointer is not warped under *mouse follows focus*. A click on it is always honored, KiwiDesk's own Settings window included ([#1281](https://github.com/KiwiCanopy/KiwiDesk/issues/1281)); outside a scrolling Space a window that went where it was placed keeps its cmd-tab. Opening Settings from the menu bar, the App menu or the `open_settings` chord is never bounced (#1281). Two more reports are honored ([#1345](https://github.com/KiwiCanopy/KiwiDesk/issues/1345)): the window a macOS Desktop switch just restored as that Desktop's last focused window, and any report whose bounce would bring back a window sitting on a Desktop no screen is showing. A bounce renews the two seconds while the placement itself is less than two seconds old, so an app that keeps bouncing keeps being bounced — and a lockout, your own retries included, ends at most four seconds after KiwiDesk last moved the window or stepped off it. | Some apps answer being moved by focusing themselves — the Android Emulator's Qt shell does, 0.7–1.5 s after any pan that moves its window, on screen or off, after a focus command steps off it with nothing asked of it, and 1 s after a Space switch parks it (measured 2026-09-05), and it retries — and that report has exactly a cmd-tab's shape; where the window landed discriminates nothing (the emulator complied within 9 pt and bounced regardless), so a genuine cmd-tab onto a scrolling window KiwiDesk moved less than two seconds ago, or back onto the one you stepped off, is bounced for those seconds too ([a placement bounce is the app's answer](design-decisions.md#a-placement-bounce-is-the-apps-answer-not-the-users-1161)). | `TilingEngine.placements` (`PlacementLedger`, stamped at `applyFrame` / `setFrame`, the displacement noted by `focusWindow`, age-bounded, never consumed, renewed through its bounded `renew` door) and `KiwiCore.placementBounce`, consulted by `handleWindowFocused` above the focus-follow ([#1161](https://github.com/KiwiCanopy/KiwiDesk/issues/1161), `PlacementBounceTests`, `PlacementDisplacementTests`, `PlacementLedgerTests`, `PlacementBounceSeamTests`). | Click the window — a click is always honored — or cmd-tab again once four seconds have passed since KiwiDesk last moved it or stepped off it. For the Settings window, open it from the menu bar or the chord, which are never bounced. |
| After a **macOS Desktop swipe**, KiwiDesk raises no stand-in for the window that left with its Desktop — whatever macOS brings forward keeps the focus until the next focus report — and none of its focus corrections (the placement bounce, the same-app sibling re-report, the accessibility-steal return) is performed when the window it would bring back is not on screen: that report is honored instead. The residue: an app whose window was the Desktop's **last focused** window and that focuses itself, clicklessly, within half a second of returning is honored, not bounced. | Raising a window the compositor is not drawing makes macOS switch to the Desktop that holds it, the window such a correction names is the one the user just left — still in state because a slow app's destroy notification trails the swipe by seconds — and the window macOS restores on a return has exactly a bounce's shape, so the record of which window each Desktop last had focused, read only for a fresh return, is the discriminator, and inside that half second it cannot tell the OS's restore from that same window's own bounce ([a raise across Desktops is a Desktop switch in disguise](design-decisions.md#a-raise-across-desktops-is-a-desktop-switch-in-disguise-1345)). | `KiwiCore.raiseCrossesDesktops` reads the compositor's on-screen flag and whether the window's hosted Space is one a screen shows — either refuses ([#1410](https://github.com/KiwiCanopy/KiwiDesk/issues/1410)) — and `focusWindow` refuses the verb whole on it; the three re-asserts stand down through `reassertCrossesDesktops`; `departedWithDesktop` is the close-return stand-down's arm and `isRestoredDesktopFocus` the placement distrust's ([#1345](https://github.com/KiwiCanopy/KiwiDesk/issues/1345); `DesktopRaiseGateTests`, `DesktopRaiseGateArmTests`, `DesktopDepartureStandDownTests`). | Click the window you want; to reach a window on another Desktop or change Desktops on purpose, use `focus_desktop` or Open-or-Focus, which switch rather than raise. |
| After a **macOS Desktop swipe**, a Finder window on the Desktop you left can stay in its space's row for a while — it is still listed, still counted, and comes off at a later sweep or when Finder itself closes it. Nothing visible follows: it is not raised, and the Desktop does not switch back. Measured 2026-09-13 with a compositor probe and the event stream beside the log. | Finder keeps reporting a window in its accessibility list after macOS hides the window's Desktop, where every other app drops it, so the removal sweep sees nothing gone, and the sweep is census-blind during the switch grace (#1157) because the census double-exposes both Desktops while the compositor settles — a stale row is bookkeeping, a wrong removal moves a window. | The compositor's two reads are the one authority a raise consults (`KiwiCore.raiseCrossesDesktops`, #1345/#1410), so the residue can never become a Desktop switch; the settle's own arm (#1364) never re-asserts a window the switch removed either. | None needed. The row corrects itself at the next reconcile of Finder — a click into Finder, or its own destroy notification for the window. A Finder-aware removal is not planned unless the stale row is ever seen to act ([the settle never re-asserts a focus the switch removed](design-decisions.md#a-raise-across-desktops-is-a-desktop-switch-in-disguise-1345)). |
| A multi-slot focus jump (an App Bar click) in a Scrolling space walled on **both** sides plays as a sequence, not an instant swap: the free middle window visibly slides between the wall piles — behind the focused plane — and the pile restack and focus front land only when that slide settles ([#878](https://github.com/KiwiCanopy/KiwiDesk/issues/878), owner QA 2026-08-18). Adjacent-step flips between wall-pinned windows stay instant, because there nothing moves at all. | With both edges walled the jump target sits pinned at its wall, fully covered by the free window, so raising it early would pop it up through its still-moving cover (the [#143](https://github.com/KiwiCanopy/KiwiDesk/issues/143) artifact), and the restack for jumped-over windows must consume settled frames, since armed before the retile it restacks against pre-pan geometry ([#153](https://github.com/KiwiCanopy/KiwiDesk/issues/153)). | The stationary-reveal raise (row above) and the multi-slot jump restack ([#674](https://github.com/KiwiCanopy/KiwiDesk/issues/674)) both ride the animation-settle signal (`KiwiCore+Settle`), each for its own reason. | `animations.set_scroll_duration` shortens the slide; `animations.set_on_scrolling(false)` makes jumps instant frame-sets with an immediate restack. |
| The `mouse.*` toggles are **per-profile** settings: switching profiles can silently flip them, and a profile saved before a toggle existed loads with it off. | They live on the settings root profiles serialize — the same home as `animations.*` and `mouse_resize` ([#186](https://github.com/KiwiCanopy/KiwiDesk/issues/186)) — and a sparse behavior-override seam (`KeyLayerOverride`-style) for a pair of bools is the premature generic override `.claude/rules/profiles.md` forbids until a client needs one value to differ by profile. | Profiles serialize `TilingSettings` wholesale, and missing keys decode to their defaults by the profile contract. | Set the toggle in each profile you use (re-saving captures it); revisit the placement if a real global-behavior tier ever emerges. |
| On macOS 14.0–14.3 the checked layout in a Space's right-click **Layout** menu shows no "not saved to profile" subtitle when the session layout drifts from the profile ([#752](https://github.com/KiwiCanopy/KiwiDesk/issues/752)); the menu itself still works, and the Space item's VoiceOver actions still name the subtitle. | `NSMenuItem.subtitle` is a macOS 14.4 API and the deployment target is 14.0 ([#123](https://github.com/KiwiCanopy/KiwiDesk/issues/123)); the subtitle is the menu's statement that a layout is temporary ([#1179](https://github.com/KiwiCanopy/KiwiDesk/issues/1179)) — Settings narrates the profile, not the session. | One `#available(macOS 14.4, *)` gate in `BarMenu`'s item builder serves every row the bar menus draw; the VoiceOver action names append the subtitle without it, and the Keep row's own enablement still answers, arming whenever any screen is running a temporary layout. | Read the Keep row: enabled means at least one screen is on a layout the profile does not have. Which Space it is the subtitle would have told you — compare each Space's checked layout against what the profile holds. |
| With macOS **"Automatically hide and show the menu bar"** on, a pointer at the top of the screen reveals no KiwiDesk menu bar while a KiwiDesk window is the active one — the Settings window, in practice, being the one you keep open ([#329](https://github.com/KiwiCanopy/KiwiDesk/issues/329)'s symptom by a second route). On **macOS 26** nothing reveals. On **macOS 27** the *previous* app's bar reveals: macOS activates the last regular app to have one to show, and the note below the table covers the focus that moves with it ([#1532](https://github.com/KiwiCanopy/KiwiDesk/issues/1532)). (Owner-observed on macOS 26.6.2, 2026-08-24, and on 27.0, 2026-09-20.) | Only a `.regular` app owns a menu bar, and promoting KiwiDesk while a content window is up is the promote-on-open / demote-on-close rule [Permanent accessory mode](design-decisions.md#permanent-accessory-mode-no-activation-policy-switching) retired after one reachable close order stranded the app `.regular` with nothing on screen and broke the `front == focused.pid` test every focus command denial rests on. | `main.swift` sets `.accessory` once at launch and nothing else may change it — `ActivationPolicySeamTests`' `allowed` map is the one copy of who may, its two entries that launch and the `SingleInstanceGuard` alert, which exits before any window can outlive the promotion; `MainMenu` is built only so AppKit can route key equivalents to the key window (the Settings text fields' Cut/Copy/Paste/Undo) and is never displayed under `.accessory`; the tiled slot reaching the top edge is not the cause — `GeometryUtils.axVisibleFrame` reclaims the auto-hidden strip for every tiled window, not only KiwiDesk's own. | Click another app's window, which restores the reveal at once on macOS 26, or turn the auto-hide off (System Settings ▸ Control Center). None planned — the fix and the ruling are the same lever pulled in opposite directions. |
| If **Spotlight indexing is disabled** for an app's volume (`mdutil -i off`, a locked-down/managed Mac) or the app was **just installed** and isn't indexed yet, the picker shows its **English** disk name instead of the localized one (e.g. "System Settings", not "Systemeinstellungen"). Normally every app is localized correctly. | App names come from Spotlight's `kMDItemDisplayName` — the index Finder/Dock/Spotlight read, so it localizes from KiwiDesk's English-only process where a bundle-local lookup can't — and without an entry no public API localizes the name from such a process (the limit AeroSpace also hits, naming only running apps), so it falls back to `FileManager.displayName`, which resolves in the process's English locale. | `localizedName(url:)` reads `kMDItemDisplayName`, falling back to `FileManager.displayName`; the picker stores the bundle id (`AppRef`) as identity, so the name is presentation only. | Re-enable Spotlight indexing (`mdutil -i on`), or wait for indexing to catch up; the rule keys on the locale-independent bundle id regardless ([#263](https://github.com/KiwiCanopy/KiwiDesk/issues/263)). |
| The picker's installed-app list is a **one-shot snapshot** taken the first time any picker opens: an app launched mid-session from outside the scanned disk roots (a running-only app like Finder that wasn't running at first open) won't appear until KiwiDesk relaunches. Disk-installed apps are unaffected. | The list is read from a process-cached snapshot so the popover renders fully populated the instant it opens — staging it through view `@State` on open raced the popover presentation and rendered blank until a keystroke — and only the running-app union is time-sensitive. | The picker reads `KeybindingCatalog.installedAppsSnapshot` (a `static let` computed once), not a per-render `installedApps` query, avoiding both the empty-then-fill race and a rebuild per keystroke ([#263](https://github.com/KiwiCanopy/KiwiDesk/issues/263)). | Relaunch KiwiDesk to re-snapshot; disk-installed apps (the bulk) never need it. |
| An app with **no bundle identifier** (a rare unbundled or legacy helper process) can't be targeted by an app rule (`float_rules`, `ignore_rules`, `app_rules`) or by `focus_or_spawn`; its windows match no rule and tile normally. | App rules key on the bundle identifier, the only stable, locale- and rename-proof identity, and a name-based fallback for id-less apps would reintroduce the ambiguity (two apps sharing a display name, locale drift) that keying on the id removes. | Window identity is `NSRunningApplication.bundleIdentifier`, captured once at attach and stored on `ManagedWindow.appBundleID` (`AppRef`); a nil id stays nil and matches no rule ([#262](https://github.com/KiwiCanopy/KiwiDesk/issues/262)). | None — effectively every user-facing app is bundled and has an identifier; the blind spot is a handful of window-less helper processes not worth managing. |
| A **thick** focus border at **small gaps** makes neighbouring windows' rings touch or visually merge, and at 0 pt gaps they overlap. | The ring is a pure post-layout overlay with no automatic gap coupling; the stroke's configured width is its outward reach, a renderer-only overlap sits behind the target and does not count toward visible thickness or gap fitting (rounded keeps a small seam allowance, square reaches deeper under the corner reveal), the failure mode is a soft visual merge, never window-content clipping, and an automatic minimum-gap floor would silently widen a user's `gap = 0` the moment borders turn on, so sizing gaps to the border stays a choice, never a floor. | The border is rendered independently of layout ([#278](https://github.com/KiwiCanopy/KiwiDesk/issues/278)); the width is bounded to 20 pt, but a gap given as a number does not follow it. | Set gaps at least as wide as twice the border (or run `border.fit_gaps`), or lower the width. The shipped defaults sit exactly on that line rather than clear of it: a 5 pt ring reaching into a 10 pt inner gap meets its neighbour's edge-to-edge with nothing to spare, which is why 5 pt is the widest default that tiles cleanly and 6 pt would already overlap. So the merge starts the moment gaps narrow, not at some later threshold. |
| The focus ring is drawn **below** each window (its lower reach picks up the window's own drop-shadow, and the corner is a filled seam, not a floating hairline), not on top. | Below-order is immune to the per-keystroke compositor reorder storms some apps (Firefox/Zen) emit — the ring's `order(.below)` re-stack is flicker-free, unlike the above-order re-stack (#357), which is crisper and shadowless but can flicker on those apps — and, reading each window's real corner radius, it hugs the corner cleanly, the drop-shadow reading as subtle depth. | The ring is a separate overlay stacked relative to the target: one `AppKitBorderOverlay` panel ordered beneath it (below-order) or on top of it (above-order). Below is the default, and the square ring's hidden overlap is derived from the real radius so large-radius corners don't gap (`BorderGeometry.squareHiddenOverlap`, [#361](https://github.com/KiwiCanopy/KiwiDesk/issues/361)). | `border.set_draw_order` exposes above-order for anyone who prefers the crisp, shadowless corner and can accept the flicker on Gecko browsers. |
| A focused-window shortcut (`focus`, `swap`, `resize`, `make_floating`, `move_to_space`, `move_to_track`, `stack.promote`/`demote`, …) is **rejected without acting** while an ignored panel (Ghostty's quick terminal) or an unmanaged/ignored app holds the foreground — and, for the brief moment during an app-activation or self-raise race before the OS frontmost app catches up to KiwiDesk's focused window. | Acting on the implicit focused window while a *different* window is frontmost would silently mutate a window the user cannot see, so the command fails closed until the OS foreground genuinely matches the managed focused window; an unmanaged panel that never emits any focus notification cannot set the ignored-panel latch, so a shortcut fired while it is up relies on the frontmost-pid check alone. | One semantic preflight at `KiwiCore.execute` (`FocusedCommandPolicy` classifies the focused commands; `focusedCommandDenial` requires the OS frontmost pid to equal the focused managed window's pid, the event loop to still observe it, and no ignored-panel latch for it) — shared by Lua, CLI, and IPC, else it refuses and says which clause failed ([#292](https://github.com/KiwiCanopy/KiwiDesk/issues/292)). The "focused managed window" is the focus anchor (`focusedWindowID`), so a frontmost sticky traveler — tiled ([#431](https://github.com/KiwiCanopy/KiwiDesk/issues/431)/[#435](https://github.com/KiwiCanopy/KiwiDesk/issues/435)) or floating, keyed on its render space ([#416](https://github.com/KiwiCanopy/KiwiDesk/issues/416)) — is recognized as the foreground owner, not mismatched against the stale local slot it can never occupy. | Bring the managed window back to the foreground (click it, or dismiss the panel so its app re-reports a managed window) and re-issue. Global config, `focus_space`, spawns, profile ops, and explicit App Bar clicks are never gated. |
| A **native-tab window** (Finder, Terminal, Ghostty) is managed as **one** window that follows whichever tab is active — its tabs can't be split into separate tiles, and there is one App Bar item for the group, not one per tab. | Native tabs are separate `NSWindow`s the app owns, with only the active tab ever visible to AX, and splitting a tab into its own tile would need cross-process `NSWindow` reparenting KiwiDesk cannot perform; the app's own tab bar already expands the tabs, so App Bar sub-items would be un-Mac-like. | Background tabs never appear in `kAXWindowsAttribute` and mint a fresh `CGWindowID` per switch ([#308](https://github.com/KiwiCanopy/KiwiDesk/issues/308) probe); the event loop coalesces the same-frame vanish/appear into `.windowRekeyed` (`TabReconciler`), preserving the flat one-slot-per-group state. Detection is temporal (a tab group on either side + same frame within tolerance, in one reconcile pass), so two narrow same-frame false-merge edges are accepted — same-app windows stacked in an `OverlapStack` pile, and a tab carrier spanning two macOS Desktops at the identical tiled frame (suppressed by a post-Desktop-switch grace window) — both needing the vanish and appear in one pass and self-healing on the next reconcile. | None in-app — a cross-process split is impossible. Whole-app opt-out via `ignore_rules` if a specific app's tab behavior misbehaves. |
| Floating and sticky windows never merge into multi-window same-app groups in Space Bar items; they always render as individual single-window item slots. | Merging a floating or sticky window into a multi-window group (e.g. 2 Terminal windows merged into a group item with count "2") hides which individual window is floating or sticky behind an aggregate count, and its corner state badges (pin/layer) are identifiable only while the window is its own item slot. | `KiwiCore.adjacentRuns(of:specials:)` treats `isFloating` and `isSticky` windows as group terminators, isolating each into its own 1-window run ([#414](https://github.com/KiwiCanopy/KiwiDesk/issues/414)). | Tiled windows of the same app still group adjacent runs as expected; un-grouping applies only when a window holds a special state (floating or sticky). |
| `resize` issued while a **traveling sticky window** — tiled or floating — is frontmost adjusts the *local* focus's slot (its master/stack/track ratio or per-window weight), not the traveler's — unlike `focus`, `swap`, `toggle_sticky`, `toggle_floating`/`make_*`, and `move_to_space`, which all act on the traveler via the focus anchor ([#431](https://github.com/KiwiCanopy/KiwiDesk/issues/431)/[#416](https://github.com/KiwiCanopy/KiwiDesk/issues/416)). | A per-space weight is keyed by window id, writing one under a non-member traveler would orphan it (never pruned, recycled-id hazard [#308](https://github.com/KiwiCanopy/KiwiDesk/issues/308)), and a traveler carries no stored ratio to nudge, so the write lands on a real member and applies once the traveler departs — a transient reference mismatch, never data loss. | Implicit-focused verbs resolve against `StateCoordinator.focusAnchor` (the OS-frontmost traveler, tiled-injected or floating-rendered), and the #292 guard vets the same anchor (`focusedWindowID`) so the command is no longer denied cross-app ([#431](https://github.com/KiwiCanopy/KiwiDesk/issues/431)/[#435](https://github.com/KiwiCanopy/KiwiDesk/issues/435)); `resize` alone stays on `space.focused`, for the orphan reason. | Re-issue `resize` on the traveler's home space, where its id is a real member the space can own and prune. |
| Swapping or drag-reordering a traveling tiled-sticky window on a **non-home space** does nothing to its position (the reorder partner stays put; a bar drag of the traveler is a no-op; a mouse drag — or mouse resize — of the traveler snaps back to its injected slot on drop). The move is *not silent*: the traveler's mark briefly flashes a pill naming its home space — on the mouse path when the traveler is dragged ([#421](https://github.com/KiwiCanopy/KiwiDesk/issues/421)) or another window is dropped onto its slot, and on the keyboard path for **every reorder verb that targets or originates at the traveler** — directional `swap`, `track.swap`, `stack.promote`/`demote`, `move_to_track` — where the pill lands on the traveler (the window that can't move), not the trier ([#435](https://github.com/KiwiCanopy/KiwiDesk/issues/435)). The keyboard path has no snap-back motion, so the pill's own entrance carries a small scale overshoot as the acknowledgement. | Translating a foreign-space reorder back into a home-array move is a non-goal of #414 v2, and `Space.swap`/`move` membership guards make the no-op safe. | Injection is derived, never stored: only the home array is real, and every `Space` mutation guards on membership. | Reorder it on its home space — the derived slot follows everywhere. A possible future home-array translation ([#414](https://github.com/KiwiCanopy/KiwiDesk/issues/414) notes it as out of scope for v2). Keyboard-swap-onto-a-traveler is a *semantic* refusal, so it belongs to the pill ([#435](https://github.com/KiwiCanopy/KiwiDesk/issues/435)), not the dead-end ring rubber-band ([#436](https://github.com/KiwiCanopy/KiwiDesk/issues/436)) — that cue fires only on a true no-candidate boundary (`.fail("no window … of focus")`), which a found-but-unswappable traveler is not. |
| A tiled-sticky window caught in a **whole-region cascade** (the emergency min-size cascade every layout falls back to) piles with the rest. | A whole-region cascade has no fully-tiled slot to give — every window is reduced to a title-bar sliver — so there is nothing to exempt the sticky into, and its title bar stays reachable like every other cascade member. | `OverlapStack.frames` is the physics fallback when not even one min-size window fits. | None planned — resize the space or close windows; the pile is already the emergency shape. |
| While a tiled-sticky traveler visits a **track space at index 0** (or at any track head slot), that track's custom width temporarily reverts to the default share, snapping back when the traveler leaves. | Track head weights are keyed by the head window, the visiting traveler becomes the (implicit) head, and storing a weight under a non-member id would orphan it (never pruned, recycled-id hazard #308), so `resize` writes key the first local member and apply once the traveler departs — a transient wobble, not data loss. | `Space.trackWeights` is keyed by the track's head window (#128), and injection is derived — the traveler is never a member whose entries the space could own or prune. | Resolve the head weight against the first local member at read time if the wobble ever matters in practice. |
| `track.swap`'s overflow-block gauge can misjudge by one track at the edge — an over- or under-cautious refusal, never a wrong swap — while a tiled-sticky traveler visits a track space (the gauge reads the injected list, the mutation partitions the local array). | The mutation stays safe (membership guards; the focused window is always local), and translating the gauge to the local array is the non-home-reorder non-goal's territory. | The gauge and the mutation consume different derivations: reads see the rendered (injected) space, writes own only the local array. | Re-derive the gauge from `localTiledMembers` if the edge ever bites in practice. |
| `KiwiDesk.exec` (and `os.execute`) **dedups identical commands by default**: while one copy of the exact command string is in flight, a second `exec` of it is skipped and its callback never fires. | For per-event hook pokes to a receiver that re-queries full state (the sketchybar bridge), a second poke while one is pending is redundant, and deduping caps a wedged receiver at one stuck child per command instead of thousands ([#467](https://github.com/KiwiCanopy/KiwiDesk/issues/467)); it edges past "Lua is open" (§2.7) only for running two identical commands at once on purpose, which the opt-out covers. | The launcher tracks an in-flight count per exact command string and skips a dedup launch while it is non-zero (`ExecLauncher.inFlight`); the raw `launch` primitive defaults dedup off, the opinionated default-on lives at the Lua boundary (`KiwiCore+ExecAPI`). | Pass `dedup = false` (the 4th `exec` argument) to run identical commands in parallel; the callback then fires normally. |
| The first-run starter setup can seed more spaces than the number row has keys — its budget reaches ten, and min-one-per-screen pushes past that on more than ten screens — but only the first ten get a default digit shortcut; spaces 11+ ship with no `⌃⌥`/`⌃⌥⇧`/`⌃⌥⌘` binding. | The number row has exactly ten keys (`1`…`9`, `0`), and a two-key or lettered default for the overflow would be less predictable than leaving it to the user; every space stays reachable and bindable, only the *default* shortcut is absent (#466, "approachable by default, powerful on demand"), and the budget stops growing at ten for the same reason. | `DefaultKeybindings.digitCapacity` caps the per-space rows at ten and maps the tenth to `⌃⌥0`; `StarterAllocation` soft-caps the budget at ten but lets min-one-per-screen outrank it, so a very wide screen setup still out-runs the digit keys. | Reach spaces 11+ from the Space Bar, or bind them yourself in the Keybindings editor (any space is bindable, by name). |
| If an Accessibility-permission revoke (`stop()`) fires while an exec child is *genuinely wedged* (a grandchild holds its output pipe past EOF), that child's bookkeeping — and its in-flight dedup tally — leaks for the process life, so that exact command string stays dedup-blocked even if its receiver later recovers. | The window is tiny (the stop must land in the interval a child holds the pipe past EOF), clearing the entry would leak the Lua callback ref when the child's later EOF reap finds no entry, and a child is never SIGTERM-ed after management has torn down (children are fire-and-forget, §5) ([#467](https://github.com/KiwiCanopy/KiwiDesk/issues/467) / [#37](https://github.com/KiwiCanopy/KiwiDesk/issues/37)). | `cancelWatchdogs()` cancels the timeout watchdog but leaves the `running`/`inFlight` entry, since only the child's own eventual termination can safely release it (`ExecLauncher`). | Reload the config (a fresh VM and launcher) if a hook command stays silently dedup-blocked after an AX-permission cycle. |
| A Lua call that **blocks outside Lua** freezes all of KiwiDesk until it returns — tiling, shortcuts, the bars, borders and the CLI — whether it runs in `init.lua`, an event hook or a key binding: for example, any file access (`io.open`, `io.lines`, `dofile`, `require`, `os.remove`) on a FIFO or a stalled network volume, or a C module loaded through `require` or `package.loadlib` ([#3918](https://github.com/KiwiCanopy/KiwiDesk/issues/3918)). | The 500 ms watchdog is checked from a hook that runs between Lua instructions, so it stops a runaway Lua loop but never runs while a C call executes none. Moving the VM off the main actor would redesign the whole Lua bridge, a timeout cannot interrupt a thread stuck in a system call short of killing the app, and removing `io` or `package` would break configs that use them as intended. | `LuaInterpreter` is `@MainActor`, every function it registers is a main-actor closure into Core, and a config load runs `init.lua` synchronously; the watchdog is an instruction-count hook. `os.execute` runs fire-and-forget and `io.popen` is disabled, so neither blocks (`neutralizeBlockingOSCalls`). | Force-quit KiwiDesk (⌥⌘⎋), remove the call from `init.lua`, and start KiwiDesk again. Run a slow command through [`KiwiDesk.exec`](lua-reference.md#kiwideskexec) with a callback, which returns at once. |
| KiwiDesk never animates a **macOS Desktop switch** in either direction — windows simply appear in place once the Desktop settles. | macOS stops reporting an inactive Desktop's windows to Accessibility the moment the Desktop changes — the outgoing side is unreachable before KiwiDesk could cover it, and the incoming side's windows become addressable only after macOS's own swipe already played — so a KiwiDesk transition would cover only whichever fragment is reachable. | Windows on other Desktops never appear in `kAXWindowsAttribute`, so `handleDesktopChange` re-tracks and retiles with `animated: false` — the same OS visibility boundary behind the Desktop rows in this table — one that `focus_desktop` and `move_to_desktop` do not change, since driving a Desktop does not change what Accessibility reports of it. | macOS already animates its own Desktop swipe, and a Desktop switch KiwiDesk performs names the Desktop it lands on ([`set_desktop_cue`](lua-reference.md#set_desktop_cue)); KiwiDesk will never ask you to disable SIP to change this. |
| Settings search does not reach the controls inside a per-Space **Customize** override editor — searching a label that appears only there finds nothing (the same words on the Layout Defaults layout cards are found normally). | A search result navigates to a destination and then reveals a target inside it, and a per-Space field belongs to one Space: a result would have to pick which Space to open, and the user named none; the override rows mirror `layout_params.*` labels the Layout Defaults cards carry, so the user's word stays findable ([#277](https://github.com/KiwiCanopy/KiwiDesk/issues/277)). | The index is static — the census's settings plus each destination's control catalog — and the per-space override fields are uncataloged. A link that already knows its Space does open that Space's settings (`SettingsSurface.space`); search has none to give. | Search the same setting's global home (Layout Defaults) and use a space's **Customize** override editor to deviate from it; revisit if the per-control catalog ever indexes the per-space fields. |
| Running BOTH auto-start paths — the **Start at login** item and the `kiwidesk service` LaunchAgent — makes crash supervision a coin flip. Both launch KiwiDesk at login, the instance lock keeps that to one process, and only the launch that WON is the one launchd can supervise; if the login item won, the agent's job sits loaded with no process and nothing is watched. | Settings offers no crash supervision, so this state is assembled on purpose by running `kiwidesk service start` while the login item is also on ([#1071](https://github.com/KiwiCanopy/KiwiDesk/issues/1071)) — which `service start` says is happening, and tells you to run one; both paths stay wanted, since `SMAppService` is the mainstream login item and the service's `KeepAlive` supervision needs `RunAtLoad` to recover from a login-time crash (a sandbox being unable to write a LaunchAgent or spawn `launchctl`), and making launchd win the race would mean quitting and relaunching the app the user is standing in. | The [#196](https://github.com/KiwiCanopy/KiwiDesk/issues/196) single-instance lock keeps two launch triggers to one process; launchd can supervise only a process it spawned itself, so whichever launch loses leaves its job idle, and `AutoStartManager.level` reads `isLoaded`, which is `launchctl print` succeeding, so an idle job still reports as loaded (#341's own case). | Run one path. `kiwidesk service stop` leaves the login item; turning **Start at login** off leaves the service. While the service is loaded the Settings checkbox says so and stays inert. |
| Open-or-Focus cycling (a repeat press of `focus_or_spawn` while one of the app's windows is focused) reaches the app's windows on **other Desktops** only where KiwiDesk can switch Desktops; on a Mac where it cannot, the ring is the windows KiwiDesk currently tracks, and a repeat press while the app is already frontmost does not pull those Desktops forward. Either way a window found at boot on an away Desktop that no Space has filed yet is not in the ring until that Desktop is first shown. | The ring holds each Space's row in the order it will return in, away windows included ([#1146](https://github.com/KiwiCanopy/KiwiDesk/issues/1146)), and cycling onto an away window is a Desktop switch, which only KiwiDesk's Desktop switch can perform ([the bridge is not a SIP escape hatch](design-decisions.md#the-window-management-bridge-is-not-a-sip-escape-hatch)); an unfiled window belongs to no row and a deterministic ring cannot place it. | `cycleToNextWindow` reads the rows with `withAwayMembers` and reaches through `reachAwayWindow` when `canSwitchDesktops` ([#637](https://github.com/KiwiCanopy/KiwiDesk/issues/637), `OpenOrFocusReachTests`). | On a Mac where KiwiDesk cannot switch Desktops, switch to the other Desktop yourself — its windows rejoin the cycle immediately — or use macOS's own app window cycling. |
| Open or Focus restores a minimized window only when the app has nothing open on **any** Desktop — but on a Mac where the per-Desktop window list cannot be read, a window on another Desktop is invisible again and the shortcut un-parks the local minimized window instead of switching to the Desktop that already has one. | The un-park gate reads the app's `kAXWindows` on the shown Desktop plus the away ledger's windows that the per-Desktop list reports UP ([#1146](https://github.com/KiwiCanopy/KiwiDesk/issues/1146)); without that list there is no second witness, and restoring a window where the user is standing is the gentler wrong guess ([#673](https://github.com/KiwiCanopy/KiwiDesk/issues/673)). | `launch` reads `awayReach(bundleID:)` beside `readAppWindowCensus` and un-parks only when both are empty (`OpenOrFocusReachTests`); the AX census is not the WindowServer's `.optionOnScreenOnly` count, which would also hide the windows of an app hidden with ⌘H. | Re-minimize the restored window (⌘M) and switch to the Desktop that holds the visible one; the wrong guess costs one keystroke and never loses window state. |
| Editing gaps, `min_window_size` or a layout ratio **in the Settings app** shrinks a pane with the old first-frame snap, while the same edit from Lua or the CLI slides its shared edge smoothly ([#593](https://github.com/KiwiCanopy/KiwiDesk/issues/593)). Growing is smooth on both paths. | The smoothing is a *promise* that every window in the pass is spring-sized, which only a caller that knows exactly what it changed can make, and a Settings save applies whole config — it can change the layout mode or window membership in the same pass, where a gradual shrink leaves a newly-placed window overlapping the sibling still vacating its room ([#45](https://github.com/KiwiCanopy/KiwiDesk/issues/45)). | GUI edits land through `KiwiCore.applyProfileScopedState`, one apply for the whole scoped config, which retiles without a sizing promise; the Lua/CLI setters raise the promise beside each individual ratio or gap write (`BatchSizing`). | **Ratios only:** use the **Grow / Shrink width** (or height) shortcut, which makes the same change with the smooth motion — press `⌃⌥K` for the chord your own setup uses, since an install seeded before the `⌥⌘` size layer keeps the chord it was given. **Gaps and `min_window_size` have no GUI-side workaround** — the Lua/CLI setter animates smoothly but is not one for a GUI-managed user, because the next Settings save assigns `tiler.settings` wholesale (`applyProfileScopedState`) and overwrites it. The resulting geometry is identical on every path; only the shrink animation differs. |
| A window-arrangement snapshot from **before the current boot** never has its window ids replayed at launch — and the **first launch after a manual backward clock change** can wrongly admit a pre-boot snapshot's ids. | Window ids are only meaningful within one boot, and gating on boot time removes the dominant case — a reboot, where stale replays filed random windows into old spaces — with one cheap comparison; the backward-clock edge fails toward the pre-gate status quo at worst, and the forward-clock case fails benign. | The gate compares `StateSnapshot.capturedAt` against `kern.boottime` (`SystemBoot.time`, [#633](https://github.com/KiwiCanopy/KiwiDesk/issues/633)); both are wall-clock. | **General ▸ Files & Reset ▸ Saved window arrangement ▸ Discard** clears a suspect snapshot on demand. |
| Taking a window into native fullscreen can flash the App/Space Bar onto the fullscreen screen for a split second before it disappears. | The fullscreen flip retiles immediately (the layout must re-partition around the window's now-exempt slot), and during macOS's transition the per-screen query can still answer with the Desktop the animation is leaving — a stale "still on a Desktop" verdict for one beat — while delaying the retile would trade a cosmetic flash for real staleness in the layout. | The bar builders read `NativeSpaces.currentSpaceIsUser(display:)` live per retile ([#670](https://github.com/KiwiCanopy/KiwiDesk/issues/670)); the `desktopChanged` that always follows the transition re-syncs both bars, which is what retires the flash. | None planned — the window is bounded by macOS's own transition animation; the follow-up sync is guaranteed by the same event that completes the switch. |
| Two screens of the **same model** are told apart by the number macOS adds to their names (seen on macOS 27.2). That number is dropped when only one is connected, so a stored setup naming a twin of the pair never matches a twin used alone, and either twin alone matches the same setup. What a Screen pin does on a twin used alone is in the twins paragraph below the table. | A screen is recognised by `name:WxH` because the identity has to be stable across sessions and macOS's `CGDirectDisplayID` is reassigned across reconnects and reboots, EDID serial numbers are unreliable in exactly the population that needs them (zeros for virtual, AirPlay and projector screens, missing on real panels), and every stored screen setup is keyed by that string, so changing the identity is a config-shape change. macOS 27.2 names twins "Twin (1)" and "Twin (2)" while both are connected and "Twin" alone ([#3496](https://github.com/KiwiCanopy/KiwiDesk/issues/3496)), so their fingerprints differ while paired and change when one is used alone. | `Display.fingerprint` (`Sources/KiwiDeskCore/Models/DisplayModel.swift`) is `name:WxH`, with macOS's full name; a stored screen setup matches by it (`MonitorSet`) and decides which connected screen holds which Screen number (`ScreenOrder`). Screen pins and the bars' and pocket's per-screen maps are keyed by Screen number, not fingerprint ([#3647](https://github.com/KiwiCanopy/KiwiDesk/issues/3647)). `ScreensFamilyRows.hasAmbiguousDisplays` notes two connected screens that still share a fingerprint, which only a pair macOS left unnumbered produces. | With the twin used alone, Save a profile that already holds a setup of that many screens, or use **Save as New Profile…**; a pin needs no redoing. Real fix planned in [#734](https://github.com/KiwiCanopy/KiwiDesk/issues/734): a screen identity that survives reconnects without colliding. Changing it re-keys every stored screen setup, so the change owes a one-shot `ConfigMigration` step (AGENTS.md §5), and the changelog says so. |
| A menu row — the quick menu, the bars' menus — shows **no shortcut** for a sided chord such as `Left⌘K` or for a modifier tap. | A menu's shortcut column has no side and no tap: `⌘K` there would promise the right ⌘ too, ([#2601](https://github.com/KiwiCanopy/KiwiDesk/issues/2601)), and a tap is no key held with a letter ([#1872](https://github.com/KiwiCanopy/KiwiDesk/issues/1872)). Text drawn after the row's title cannot line up with that column. | `KeyCombo.applyMenuEquivalent` (`Sources/KiwiDeskCore/Keys/KeyCombo+MenuEquivalent.swift`) sets no key equivalent for such a chord. | KiwiHub's Shortcuts side and Settings ▸ Shortcuts show every chord, sides and taps included. |
| A screen whose **bottom corners both have another screen beside, below or past them** — a landscape screen between two taller portrait ones, or one above a wider screen — shows the windows KiwiDesk parks there on a neighbour. | A parked window must stay on its own screen: parked on another screen's free corner, macOS moves it onto that screen's Desktop (measured 2026-10-29), which would break [Parking is not a Desktop move](spaces-and-desktops.md#parking-is-not-a-desktop-move). And macOS keeps a parked window's title bar about 48 pt on screen, so its body hangs off the corner into whatever lies beside and below it. | With no clear corner on its own screen, every corner `TilingEngine.optimalHideCorner` can pick lands part of a parked window on a neighbour ([#410](https://github.com/KiwiCanopy/KiwiDesk/issues/410), [#2547](https://github.com/KiwiCanopy/KiwiDesk/issues/2547)). | Rearrange the screens in System Settings ▸ Displays so one bottom corner of each screen is clear ([With more than one screen](spaces-and-desktops.md#with-more-than-one-screen)). |
| Leaving Mission Control with the **swipe-down gesture** moves the focus to the window the pointer last hovered there, though you never clicked it; leaving with **Escape** keeps the focus where it was. | macOS moves the focus itself — it does the same with KiwiDesk quit (macOS 27.0.1, 2026-10-16) — and KiwiDesk follows the focus report macOS sends. Holding that report back would need a Mission Control open/close signal KiwiDesk does without, and the report looks like a ⌘-Tab, which must be honoured. | macOS ([#1920](https://github.com/KiwiCanopy/KiwiDesk/issues/1920)). | Leave Mission Control with Escape, or click the window you want in it. |
| In a Stack, Track, Grid or BSP line where windows wait behind a `+n` [overflow mark](lua-reference.md#when-windows-no-longer-fit), a shrink with two or more windows shown gives the room to the shown windows and brings no waiting window back; only a shrink of the one window shown pulls the next one in. | Pulling a window back on every shrink would bring one back whenever something waits, so a shrink would no longer shrink what it was pressed on (owner ruling on [#3672](https://github.com/KiwiCanopy/KiwiDesk/issues/3672)). | A shrink inside a run is the one pure `RunZone.press`, whose pull reads `RunZone.shrinkTaker`: while two or more windows show, the shown mates take the room ([#2709](https://github.com/KiwiCanopy/KiwiDesk/issues/2709)). | Bring a waiting window back with a focus step onto it, with `undo_layout` after the grow that pushed it out, or, where one window is shown, by shrinking that window. A command that pulls one waiting window back is [#3673](https://github.com/KiwiCanopy/KiwiDesk/issues/3673). |
| A keyboard resize of a floating window whose app holds its aspect ratio is instant: it never springs, whatever `animations.set_on_window_resize` says. | An app like mpv fits each spring step inside the asked box and lands short of the final ask, then keeps that size against a correction, so the held ratio would drift on every press. Measured on mpv 0.42.0 (2026-12-14): a sprung press landed 816 pt wide for 828 asked, and the ratio fell from 1.751 to 1.688 over ten presses; writing the exact target again 150 ms after the spring settled left 387 × 224 of 399 × 224 asked and only moved the window 5–15 pt, while ten instant presses kept it at 1.777 to 1.775 ([#2980](https://github.com/KiwiCanopy/KiwiDesk/issues/2980), [Layout and resize behavior](design-decisions.md#layout-and-resize-behavior)). | `resizeFloating` (`KiwiCore+ResizeFloating.swift`) and `KiwiCore+FloatSize.swift` animate only while no ratio is locked (`lockedRatio == nil`); `FloatAspectJudgementTests` ▸ `lockedPressIsInstant` pins it. | None planned; a free floating window still animates its resize. |

:::unreleased
A gap set to **Focus border width** follows the border, so its rings
do not merge at any width ([Lua reference](lua-reference.md#set_gap_global)).
:::

On macOS 27.3 KiwiDesk still switches Desktops, by pressing macOS's
own **Switch to Desktop** shortcut
([#3931](https://github.com/KiwiCanopy/KiwiDesk/issues/3931)). macOS
plays its slide, KiwiDesk shows no Desktop plate, and Desktops past
16 are refused, since macOS names no shortcut for them. If
`focus_desktop` says a shortcut has no keys, give it some in System
Settings ▸ Keyboard ▸ Keyboard Shortcuts ▸ Mission Control; it may
stay off. KiwiDesk turns it on for the press and off again; if
KiwiDesk is killed in that half second, the shortcut stays on until
KiwiDesk next starts.

A window moves to another Desktop there too, if it is the only window
of its app
([#3943](https://github.com/KiwiCanopy/KiwiDesk/issues/3943)).
macOS still lets KiwiDesk send a whole app to a Desktop, and takes
every window the app has. So with more windows, minimized ones and
ones on other Desktops included, nothing moves and KiwiDesk answers
`Only apps with one window can move to another Desktop`: on the
window, or in KiwiHub's footer for a move made there. A window the app minimized on a hidden Desktop before
KiwiDesk started is not counted, and moves along; so can a hidden
or minimized window while its app is not responding. Moves between
KiwiDesk Spaces have no such limit.

The placement bounce in the table above never takes a focus your
own press caused
([#3905](https://github.com/KiwiCanopy/KiwiDesk/issues/3905)): after
a click that brings an app forward, on its Dock icon or on one of its
windows or panels, that app's focus report is honored for two
seconds, however recently KiwiDesk moved its window. An app that
takes the focus with no press, or after another app answered your
press, is still bounced. The cost: a press that brings no app
forward, such as a click inside the app already in front, leaves the
next app to come forward within a second honored.

A shortcut counts the same way
([#3914](https://github.com/KiwiCanopy/KiwiDesk/issues/3914)): when
you press ⌘Tab, or any ⌘, ⌃ or ⌥ shortcut or Return that brings an
app forward within half a second, after KiwiDesk moved that app's
window, the app's focus is honored. Plain typing does not count, and
neither does the key that moved the window, so an app that focuses
itself after a focus move is still bounced. The cost: an app that
takes the focus within half a second of such a shortcut or a Return
pressed after its window moved is honored, and a ⌘Tab whose app
switcher you hold open longer than half a second after the last Tab
is still bounced, as is a ⌘Tab out of a password field, whose keys
macOS hides from every app, and an app another launcher brings
forward from a key with no ⌘, ⌃ or ⌥, such as F13. A KiwiDesk
shortcut always counts, Hyper and key sequences included
([#3919](https://github.com/KiwiCanopy/KiwiDesk/issues/3919)).

Each BSP split keeps its own ratio
([#3672](https://github.com/KiwiCanopy/KiwiDesk/issues/3672)): the
inner window of a nested pair grows and shrinks like any other.

In Stack, Track and Grid an app's minimum no longer shapes the
layout, and in BSP it shapes it only through the one-split borrow
below: a window whose cell is too small for it shows a
[cell plate](lua-reference.md#when-windows-no-longer-fit) and
is whole on screen only while it has focus, over part of its
neighbours ([#3808](https://github.com/KiwiCanopy/KiwiDesk/issues/3808)).
So a Grid or Track no longer gives a large app a wider column or
one track fewer, and KiwiDesk's own Settings window plates in a
cell narrower than its minimum, like any other app's. To
keep an app whole in its cell, give its layout a
`min_window_size` the app accepts, or float it with a
`float_rules` entry.

:::unreleased
The Settings window is at least 600 pt wide.
:::

In BSP a plated window borrows room across its own cuts only when
a window opens, closes, hides, minimizes or comes back, leaves full
screen, or moves, floats, tiles or goes into the pocket, and only
once its app's minimum is learned. A window that has just opened
borrows once its minimum is learned within a few seconds of the
open, while no window on the Space was added, removed or swapped
and no split was resized; otherwise it stays plated until the next such change. A
window whose own cuts cannot give the whole shortfall stays plated
([#3822](https://github.com/KiwiCanopy/KiwiDesk/issues/3822)).

A **tiled sticky** window's cell plate does not follow the window
when a Desktop switch carries it along
([#3808](https://github.com/KiwiCanopy/KiwiDesk/issues/3808)). A
cell plate is a panel that stays on its window's Desktop, and a
sticky window visiting another Space counts at `min_window_size`
there, so it is never plated as a visitor and can overlap its
neighbour where its app's minimum is larger than its cell. Float
the sticky window to keep it whole wherever it goes.

Learning a size an app refuses to grow to no longer moves the
focus ring: on a size KiwiDesk asks for on its own — a window
arriving, a slot changing as a neighbour opens or closes, a layout
switch, an explicit apply — the ring and the window's marks take
the window's own size wherever it is smaller than the ask, so the
ring makes no probe move
([#3809](https://github.com/KiwiCanopy/KiwiDesk/issues/3809)).
On a grow the app accepts, the ring grows as the app reports each
new size. The neighbours still move twice on a first encounter:
once as the window arrives, once as they take up the room it
refused. A resize you make yourself — `resize` from a key, the CLI
or Lua, or a drag — keeps a ring that leads the window, with its
bounce and pill on a refused grow.

On a [split screen](lua-reference.md#set_display_areas), two
dividers dragged or split into line become one: once the segments
meet edge to edge, a drag moves the whole line. A split is stored as its
areas' rectangles, which keep no memory of which cut came first, so
the dividers are read off the rectangles each time. To part the
line again, merge the areas on one side and split them anew, or set
the rects from Lua
([#3541](https://github.com/KiwiCanopy/KiwiDesk/issues/3541)).

To move one part of such a line alone, hold Option while you drag
it: only the areas beside the part under the pointer move, and that
drag does not snap. Merging and splitting again stays the way that
needs no pointer
([#3611](https://github.com/KiwiCanopy/KiwiDesk/issues/3611)).

A look sets the wallpaper of each screen's current Desktop. Other
Desktops keep theirs until the look is applied there, and a screen
showing a full-screen app keeps its own: the public call reaches one
screen's current Desktop, and re-applying the picture on every
Desktop visit would overwrite a picture set by hand for that Desktop
([#3478](https://github.com/KiwiCanopy/KiwiDesk/issues/3478)).

Before macOS 26, color bands can show in the look picker's background
behind a look without a wallpaper: the smooth drawing needs a macOS 26
call ([#3965](https://github.com/KiwiCanopy/KiwiDesk/issues/3965)).

A look wearing its own drawn background draws one for a screen you
connect while KiwiDesk runs. A screen connected while KiwiDesk was
closed keeps its wallpaper until you apply the look again: a launch
sets no wallpaper, since it would overwrite one you changed by hand.
Which screens took the drawing is remembered until KiwiDesk quits, so
a screen first connected again after a relaunch gets the drawing back
even where you had changed its wallpaper by hand
([#3925](https://github.com/KiwiCanopy/KiwiDesk/issues/3925)).

Where a look holds a picture per screen and you connect more or fewer
screens than it was made for, each screen is found by its name and
resolution in a saved setup of that size. Two screens of one model
cannot be told apart that way: with only one of them connected, either
gets the same picture. Where two profiles number the same screens
differently, the profile in use decides, so a screen's picture can
change with the profile. Where the screens had other numbers than the
saved ones when you chose Use Current Wallpaper, because you renumbered
them without saving or KiwiDesk reordered them to fit a split, a screen
can get another one's picture until you use it again
([#3954](https://github.com/KiwiCanopy/KiwiDesk/issues/3954)).

Two screens of one model that macOS left unnumbered share a
fingerprint, so a Screen pin made on either is stored under the
lower of their two numbers, and a Space pinned to the second twin
lands on the first after a Save. On another setup of that count the
pin follows that lower number
([#3647](https://github.com/KiwiCanopy/KiwiDesk/issues/3647)).

A pair of twins and a twin used alone are setups of two different
screen counts, and a profile keeps a separate arrangement for each
count ([#3644](https://github.com/KiwiCanopy/KiwiDesk/issues/3644)).
A twin used alone is read as the first twin, so the [suggested
arrangement](lua-reference.md#the-suggested-arrangement) keeps the
first twin's Spaces where they were and moves the second twin's to
Screen 1, as it does for any missing screen. Which twin you keep
connected makes no difference: the arrangement **Use** or a Save
keeps for a twin used alone serves both, and a Screen pin of the
pair's second number never reaches it.
The same holds for a split: both twins draw the lower number's, and
the higher number's own split shows only on a setup where that
number has a screen of its own. At the upgrade, a split is kept
for the number its screen holds in the profile's first setup that
holds that screen; a split of a screen no setup of the profile
holds, or one whose number an earlier setup's split already took,
is not carried over, and that screen is split again in Settings ▸
Screens. The bars' and the pocket's per-screen edges and
visibilities follow the same rule: both twins read the lower
number's, and at the upgrade an entry for a screen no setup of the
profile holds, or for a number an earlier setup already gave one,
is not carried over.

A screen whose number's split would put an area under the minimum
window size there draws whole, and Settings ▸ Screens says so under
its name. Loading a profile numbers its screens in the first order
in which every split fits, so a split moves to a screen that holds
it; where no order fits, the loaded order stands and a screen that
cannot hold its split draws whole. A minimum window size raised
later draws a split whole rather than renumbering the screens, and
the next profile load or screen change numbers them again. With
more than six screens, no other order is tried
([#3647](https://github.com/KiwiCanopy/KiwiDesk/issues/3647)).

For a screen with **no free bottom corner**, Settings ▸ Screens and
the Mac Checklist offer to move one or more screens in your macOS
screen arrangement so every screen has one, after you say yes
([With more than one screen](spaces-and-desktops.md#with-more-than-one-screen),
[#2756](https://github.com/KiwiCanopy/KiwiDesk/issues/2756)). The
pointer then crosses between a moved screen and its neighbours
where the new arrangement puts them, not where they stand on the
desk.

In **Stack, BSP and Grid**, a gap stays beside a window at its
app's **maximum size** when no neighbour can grow into it. A Stack
column, a window in a column, a BSP side, or a Grid column or row
gives its leftover width or height to a neighbour only when every
window in it has reached its maximum; while one window in it can
still grow, it keeps its whole share. No sharing happens while a Stack
column, a BSP chain or a Grid scrolls its overflow, and a Grid
column or row crossed by a cell spanning several keeps its length.
Your stored ratios and track sizes never change. The maximum is
learned as described for minimums in the split-layout row above,
so the first arrangement after a window arrives can show the gap.
Give the app a `float_rules` entry to keep it out of the split
([#3217](https://github.com/KiwiCanopy/KiwiDesk/issues/3217)).

A screen with one clear bottom corner parks its windows there
([With more than one screen](spaces-and-desktops.md#with-more-than-one-screen),
[#3335](https://github.com/KiwiCanopy/KiwiDesk/issues/3335)).

A window an app opens **in the background** (`open -g`, a login
item, a helper) takes KiwiDesk's focus ring only when it lands in
a Space with no focused window, so the ring and your keys can still
part there. A Space with no focus takes the first window to arrive
so that switching to it has somewhere to land
([#3152](https://github.com/KiwiCanopy/KiwiDesk/issues/3152)).
Click the window you are typing in to bring the ring back.

Within **10 seconds of an
[`open_in_background`](lua-reference.md#open_in_background)**, or
of a lens opening an app through its
[`open_apps`](lua-reference.md#kiwivisiondefine_lens), one switch
to that app by keyboard (⌘Tab, Spotlight) is handed back to the
window you were in, because macOS reports an app that brings
itself forward the same way it reports a switch you made
([#3141](https://github.com/KiwiCanopy/KiwiDesk/issues/3141)). A
click on the app or its Dock icon always wins, and the hand-back
happens once per app. Press the switch again, or click. The app
whose window a lens moved the focus to is not handed back. An app
a lens opens that comes forward before its window appears is
handed back first, and its window then takes the focus
([#3497](https://github.com/KiwiCanopy/KiwiDesk/issues/3497)).

A [titled app rule](lua-reference.md#titled_app_rules) files a
window when it opens, never later: a window whose title comes to
match only after you click or press a key, after 30 seconds, or
while it has the focus, stays where it is. Switching tabs changes a browser window's title,
and moving the window then would take every other tab with it. A
web app installed to open **as a tab** opens no window, so no rule
runs: it opens in its profile's window, and KiwiDesk takes you to the
Space of the browser window macOS brings forward, which is the one
you used last and can be another profile's. Install it to open **in
a window** to give it a Space of its own
([#3341](https://github.com/KiwiCanopy/KiwiDesk/issues/3341)).

While **Secure Input** is on (a password field, Terminal's Secure
Keyboard Entry), macOS hides key presses from KiwiDesk, so a key
typed between two taps of a modifier cannot end the count: ⌘, a
letter, then ⌘ again can fire a `cmd+cmd` shortcut. No fix is planned
([#1872](https://github.com/KiwiCanopy/KiwiDesk/issues/1872)).

The same hiding reaches a
[key sequence](lua-reference.md#define_sequence): a leader written
as a combo does nothing, and keys typed while a sequence is open
reach the front app, a sequence opened by a modifier-tap leader
included. Leave the field first. No fix is planned
([#1871](https://github.com/KiwiCanopy/KiwiDesk/issues/1871)).

The same hiding reaches a shortcut on **⌘⇥**, **⇧⌘⇥** or
**⌘Space**: macOS answers the press there, so the macOS App Switcher
or Spotlight opens instead. **⌘Space** with Spotlight's own shortcut
switched off still works, unless the shortcut keeps a side. Held
down, these shortcuts fire once, so a resize does not glide and a
held **⇥** does not step on as in the macOS App Switcher.
They are measured on macOS 27.3, and on 27.2 with simulated presses
only; on another version the text beside the shortcut may be wrong.
No fix is planned
([#3136](https://github.com/KiwiCanopy/KiwiDesk/issues/3136)).

A menu row — the quick menu, the bars' menus — shows **no
shortcut** for a chord on the ✦ (Hyper) base. A menu's shortcut
column draws only ⌃⌥⇧⌘ and one key, and ✦ is KiwiDesk's own key,
remapped to F18 ([#1870](https://github.com/KiwiCanopy/KiwiDesk/issues/1870)),
so `⌃⌥⇧⌘O` would show a chord that does not fire. Text drawn after
the row's title cannot line up with that column, so the menu shows
nothing rather than a key that does not fire
(`KeyCombo.drawsInMenu`, which `applyMenuEquivalent` and
`isPressed(by:)` read; [#3470](https://github.com/KiwiCanopy/KiwiDesk/issues/3470)).
KiwiHub's Shortcuts side and Settings ▸ Shortcuts show every chord.

With **Displays have separate Spaces** off, a `move_to_desktop` that
sends a window to another screen answers before the window moves,
since the move waits for its frame to be written first. If the app
takes longer than about 150 ms, the window moves anyway, may show on
its old screen for a moment, and can land in the Space its screen
shows instead of the one named. If the window was re-created in that
moment, it does not move at all, though the command said it did. Both
leave a line in the log. Move it again
([#3048](https://github.com/KiwiCanopy/KiwiDesk/issues/3048)). No fix
is planned.

A second `move_floating` landing before the app reports the first
re-asks the same frame instead of adding to it, so it is swallowed.
This is the rapid-resize row above with its one difference: `resize`
has a spring to measure from where animation is on, and a move writes
instantly, so a press always measures from the reported frame. Holding
the key is exact. A Space switch inside that lag files the frame from
before the move, as it does for a drag or a `resize`
([#2972](https://github.com/KiwiCanopy/KiwiDesk/issues/2972)). Press
again if a burst comes up short. No fix is planned.

A press of a
[`move` or `resize` grab](lua-reference.md#gesture-actions) over anything
KiwiDesk cannot move there — the desktop, the Dock, the menu bar, a
bar, a window in full screen or on a Space nobody shows — does
nothing, and the app under the pointer never gets the click. The
pointer tap decides from the event alone, since every pointer event
on the Mac waits on it, and the window under the pointer is looked up
after the press is already swallowed
([#2447](https://github.com/KiwiCanopy/KiwiDesk/issues/2447)). Let a
key go and click again. A fix would hand the tap the managed windows'
frames, or post the press again where no window takes it.

A Space switch while `center_floating` is still moving a window can
lose the centring: the switch files the frame the window has reached,
as it does for a window `make_floating` is placing
([#3007](https://github.com/KiwiCanopy/KiwiDesk/issues/3007)). Press
it again on the way back. No fix is planned.

With "Displays have separate Spaces" off and a second screen reaching
past a screen's bottom or right edge, a window near that edge jumps up to
about 32 pt and back on a small resize, unless a neighbouring screen
sits beside the window's whole length there and no third screen reaches
past that edge. macOS refuses the size otherwise, and a refused size leaves the window stuck
([#2966](https://github.com/KiwiCanopy/KiwiDesk/issues/2966)). No escape
is planned beyond arranging the screens or turning that setting on.

:::unreleased
At such an edge, a window with no room to jump, such as one filling the
screen's height or width, first shrinks to about 32 pt short of the edge
for a frame or two (3 to 22 ms measured), then takes its new size. A held or dragged resize can repeat this at
each step
([#4224](https://github.com/KiwiCanopy/KiwiDesk/issues/4224)).
:::

A window whose close KiwiDesk judges late, most often one closing with
no animation, can keep its tile for under a second. It reads like the
first moment of native full screen, where macOS holds the window on no
Desktop for about half a second, so KiwiDesk waits and the window keeps
its slot (macOS 27.2, separate Spaces off, 2026-11-06,
[#2935](https://github.com/KiwiCanopy/KiwiDesk/issues/2935)). No escape
is planned: the wait ends by itself.

An app that keeps one axis or its ratio can show half a resize step
for a moment when a floating window's keyboard resize grows it at a
screen's right or bottom edge, or off every screen. macOS clamps a size write there until
the origin moves, so only the move tells a clamp from a refusal
([#2981](https://github.com/KiwiCanopy/KiwiDesk/issues/2981)). No
escape is planned.

A floating window whose app fixes one axis, or which sits at its own
maximum, can show its ring growing past the window on repeated resize
presses or a hold, until the screen's edge stops it, where a press says
"No room left to grow". macOS reports its size as settable, and a short answer alone
looks the same as a cell grid or a late app
([#2994](https://github.com/KiwiCanopy/KiwiDesk/issues/2994)). No
escape is planned.

A reload drops the length a grow along a run kept as well, so the
windows it pushed come back once they fit
([#2709](https://github.com/KiwiCanopy/KiwiDesk/issues/2709)).

A cross-screen float delivery is sent at most twice: when macOS
re-clamps the window both times, it stays where it was clamped,
and KiwiDesk stops re-sending it
([#2881](https://github.com/KiwiCanopy/KiwiDesk/issues/2881)).
Move or drag it to place it.

In a Scrolling row, a focus step or closing the focused window can
show the wrong window of an edge pile for the length of its slide,
until the restack at the end of it
([#2985](https://github.com/KiwiCanopy/KiwiDesk/issues/2985)).
Moving a window out of the Space, closing a window that does not hold
the focus, hiding an app, a window returning from another Desktop
with the focus, moving the focus from a float onto the row or changing
the slot size or anchor can leave it there until the row next moves, and a pile showing only a strip can show a window other
than the next one. KiwiDesk keeps only the windows that show in order,
since raising every buried window took longer than the time a restack
is given. A float you focus while the row settles has the other floats
raised once it comes to rest.

:::unreleased
During a two-finger swipe on a Scrolling row, a window arriving at an
edge it cannot slide past takes the keyboard before you lift your
fingers: macOS cannot bring another app's window to the front without
it. If the focus goes to another screen during that swipe, the window
can stay in front of the row's own until the row next takes the focus.
:::

When a new window opens with the focus and moves the row, KiwiDesk
restacks the row once it comes to rest, as after a focus step, so the
right pile window shows
([#3024](https://github.com/KiwiCanopy/KiwiDesk/issues/3024)).

After KiwiDesk restarts, the windows waiting on another macOS
Desktop come back to their Space in the order they left, but a
sticky window that stayed in that Space can land between them
rather than where it sat, and a Track column whose head was on
that Desktop can lose its divider until you next leave it. A
restart keeps each Space's waiting windows as a list, so it knows
their order but not their places beside the windows that stayed
or which of them headed a track
([#2907](https://github.com/KiwiCanopy/KiwiDesk/issues/2907),
`PendingSlotCarryTests`). Switch Desktops and back, or move the
sticky window back by hand.

The stale-bound row and the probe-pass row above say a genuine
resize forgets what was learned about a window. That holds for a
resize the app makes itself, such as System Settings switching
panes. A resize you make by hand now keeps every learned limit
its new size does not contradict: dragging a window larger keeps
its learned minimum, and only a drag below a minimum or above a
maximum clears that limit
([#2706](https://github.com/KiwiCanopy/KiwiDesk/issues/2706)).
So the stale-bound row's hand-resize remedy clears a stale
limit only when the drag goes past it; re-applying the layout
still clears it either way.

A window an app closes by itself **while the screen is locked**
keeps its tile until you unlock, then drops within one heal
tick. Under the lock neither the Accessibility list nor the
on-screen census can be trusted: a display waking behind the
lock drops every window from the census for a moment, and
trusting that would close every window and bring each back as
new at the unlock. So no close is taken from an app's window
list while the session is locked, and the apps refused are
reconciled at the unlock and on the heal ticks after it
([#2538](https://github.com/KiwiCanopy/KiwiDesk/issues/2538)).
Nobody sees the desk while it is locked, so nothing is needed.

A snapshot written in **another login session** is discarded at launch too, so after a logout and login without a restart KiwiDesk starts as it does after a restart of the Mac, rather than replaying window ids the new session may reuse ([#1385](https://github.com/KiwiCanopy/KiwiDesk/issues/1385)). That covers the Spaces as well as the windows: the active Space, a Space's layout changed from a shortcut or the CLI without saving, and held and temporary Spaces all come back as after a restart, while your saved profiles and settings are untouched.

The first launch after updating onto this version **other than through KiwiDesk's own updater** — replacing the app by hand, for one — starts fresh once in the same way: the older version's quit wrote an arrangement without the login-session mark, which is discarded by design. An update installed by KiwiDesk's own updater keeps the arrangement.

After a restart of the Mac, or a logout and login, KiwiDesk matches the windows macOS reopens to the arrangement it saved when the restart or logout began — or at a Quit of KiwiDesk up to 10 minutes before it — by app and title rather than by window id ([#1385](https://github.com/KiwiCanopy/KiwiDesk/issues/1385)); the [Quit & Restart](lua-reference.md#quit--restart) section says how. What the match cannot do is listed here. An app's windows that share one title go back to that app's Spaces in no particular order. A window that reopens with a changed title, or one more than its app had, lands as a new window, and one placed after launch joins its Space where a new window would rather than in its old slot. Held and temporary Spaces, and the Spaces a profile that is not loaded remembers, do not come back. And if a window was hidden, minimized or left with its Desktop in the 30 seconds before the restart began, KiwiDesk cannot tell macOS's quitting from your own work, so it keeps the arrangement as it stood when the restart reached it — after macOS had already closed some of the apps. A logout you cancel and then a Quit of KiwiDesk within two minutes of it still counts as the logout: the next restart puts that arrangement back. Switching profiles, or a Desktop or screen change that switches them, in the first two minutes after launch stops the matching for the windows still to come.

The focused-window shortcut row above has one exception: `focus` itself runs through the activation race when it is KiwiDesk's own raise toward the focused window — a raise pending a scrolling pan or issued a moment ago, while the managed app it left is still in front ([#1812](https://github.com/KiwiCanopy/KiwiDesk/issues/1812)). Every other focused verb still waits for the foreground.

The Layout menu subtitle row above has a remedy on every macOS: KiwiHub's view picker (`⌃⌥L`) names the layout of the Space under the pointer and adds "not saved to profile" while it drifts.

Keeping a sync folder in step ([#2324](https://github.com/KiwiCanopy/KiwiDesk/issues/2324); the ruling is in [design decisions](design-decisions.md#following-a-sync-folder-mirrors-it-one-sides-change-at-a-time)) copies one file at a time. A Save that writes several files can reach the other Mac a file at a time, so for about a second that Mac may show part of the change. A profile whose name contains "conflict" is taken for a sync app's conflict copy and does not sync. Deleting `gui.json` or `init.lua` does not delete it on the other Macs: KiwiDesk writes a starter file back on its next load, and that file syncs. A list both Macs edited — the app rules, say — is one Yours / Theirs row for the whole list in the sheet at Save, so the pick keeps one Mac's entries and drops the other's. Loading a profile or deleting a Space writes that Mac's Space list into `gui.json`, which the other Macs read only at their next launch, before a profile applies.

An App Bar item reads KiwiDesk's own layout, not what the screen draws ([#2234](https://github.com/KiwiCanopy/KiwiDesk/issues/2234)). A window KiwiDesk does not manage — a picture-in-picture video, another app's panel — covering a tile leaves the tile's item lit, a float covering a tile does too by ruling, and two unfocused floats that overlap both read lit, since only the focused window is known to be on top. Asking the WindowServer what is drawn would see all of it, at the price of a round trip on every bar refresh, which stalls under GPU load ([#1925](https://github.com/KiwiCanopy/KiwiDesk/issues/1925)).


The sticky-window row above covers the *gesture* switch too: a
sticky window with its Desktop reach on whose app drops its Accessibility element before
KiwiDesk hears of a swipe is carried onto the arriving Desktop
with its slot, sticky scope and reach pin kept
([#1215](https://github.com/KiwiCanopy/KiwiDesk/issues/1215)),
rather than staying on the Desktop you left until you return.

When you leave a macOS Desktop with a sticky window focused and
come back, that window takes the focus back once the switch has
settled, even though macOS first restores the focus to the last
window that stayed on that Desktop
([#1564](https://github.com/KiwiCanopy/KiwiDesk/issues/1564)).
A click on another window during the switch keeps your choice.

A window you closed and then reopened — an app whose close hides the window and whose reopen shows the same one again, Telegram's main window for one — comes back like a new window: to the Space its app rule names, else the Space you are on, taking the focus there in every layout, rather than to the Space you closed it in with the slot it had there ([#1414](https://github.com/KiwiCanopy/KiwiDesk/issues/1414), [#1561](https://github.com/KiwiCanopy/KiwiDesk/issues/1561); the ruling is in [design decisions](design-decisions.md)); the [#1161](https://github.com/KiwiCanopy/KiwiDesk/issues/1161) row's bounce no longer reaches it. What remains: an app that re-shows a closed window on its own, with nothing you did behind it, takes the focus once, where you are.

A window you close while it is minimized or its app is hidden opens again without the float or the sticky scope you gave it ([#3846](https://github.com/KiwiCanopy/KiwiDesk/issues/3846); the ruling is in [design decisions](design-decisions.md)). KiwiDesk does not track a hidden or minimized window, so it acts on that close only when the app quits; a window that opens with the same title after that takes both back. Until then, float the window or make it sticky again.

On macOS 27 the focus that a menu-bar reveal moves to the previous app comes back: while the previous app's bar is revealed the Settings window looks inactive, and once the pointer leaves the edge — or KiwiDesk's menu-bar menu closes — KiwiDesk returns the focus to it once ([#1532](https://github.com/KiwiCanopy/KiwiDesk/issues/1532), [#2224](https://github.com/KiwiCanopy/KiwiDesk/issues/2224); the ruling is in [design decisions](design-decisions.md)). A click in the menu bar keeps the return; another window taking the focus meanwhile, or a shortcut that moves the focus, is honored instead.

The rejection in the row above has a second form. Issued while the Space KiwiDesk shows is **empty** — after `move_to_desktop` and a `focus_desktop` to that Desktop ([Lua reference ▸ move_to_desktop](lua-reference.md#move_to_desktop)) — a focused-window shortcut is rejected, and the refusal names it: `the active Space 2 is empty; the focused window (Finder) is in Space 1 — focus_space 1 first`, which the log carries too ([#1336](https://github.com/KiwiCanopy/KiwiDesk/issues/1336); the ruling is in [design decisions](design-decisions.md#an-empty-active-space-refuses-by-name-1336)). What remains: the verb acts only on the Space you are on, so the window that `get_state` marks focused in another Space is parked, not focused, until `focus_space` brings its Space back.

Dragging a **stack** window's edge along its zone's own axis — a height drag beside a left or right stack, a width drag beside a top or bottom one — moves the dragged window's share of its zone, as the keyboard `resize` does ([#941](https://github.com/KiwiCanopy/KiwiDesk/issues/941); the ruling is in [design decisions](design-decisions.md#layout-and-resize-behavior)). What remains: a master zone lined up *along* the split has no cross-axis share to move, by the row above on masters' shares, so that drag snaps back.

**Grid** ([#763](https://github.com/KiwiCanopy/KiwiDesk/issues/763)):
a grid column or row is drawn at least as long as Grid's
`min_window_size`, taking the room from the other tracks by their
weights.

Opening an app whose [app rule](lua-reference.md#app_rules) sends its window to another space takes you there only when the app came forward **within about a second of a click or key press** with no window of its own showing — a launch, a reopen, an un-minimize — or through `focus_or_spawn` ([#1599](https://github.com/KiwiCanopy/KiwiDesk/issues/1599); the ruling is in [design decisions](design-decisions.md#opening-an-app-follows-its-window-into-its-rules-space-1599)). macOS reports that an app became active, never why, so the timing of your last press and whether the app showed a window stand in for the cause. What remains: an app a script opens other than through `focus_or_spawn` (`open -a`, say) leaves you where you are, and so does a first window that appears more than about ten seconds after the app comes forward. An app with no window showing that brings itself forward within a second of a press you made elsewhere takes you along as if you had opened it. Use `focus_space` to reach the window when you are left behind.

A slow cold start takes you there too: the press counts when the app's process started within about a second of it, even when the app then takes up to about fifteen seconds to come forward ([#2201](https://github.com/KiwiCanopy/KiwiDesk/issues/2201)). What remains: a click or key press you make between the launch and the app coming forward takes that place, so the app leaves you where you are unless it comes forward within a second of that later press.

New Window, or an un-minimize from the window switcher, pressed in the moment after a macOS Desktop switch — before KiwiDesk has read the arriving Desktop's windows, under half a second — does not take you to the window's Space when that window arrives with the switch's own windows; it opens where its app rule files it ([#2347](https://github.com/KiwiCanopy/KiwiDesk/issues/2347)). A window of the same app that the switch reveals cannot take you there instead either.

Picking a window that was already in native full screen on a Space
no screen showed as KiwiDesk started brings the app forward, until
its Space has been shown once
([#2939](https://github.com/KiwiCanopy/KiwiDesk/issues/2939),
[#2949](https://github.com/KiwiCanopy/KiwiDesk/issues/2949)).
macOS gives KiwiDesk no handle on a window whose full-screen Space is
not shown. Show the Space once from Mission Control or with a swipe;
from then on, picking it shows its Space.

Reopening an app whose last window you closed while the app kept running can take you to **another macOS Desktop**. Some apps — Microsoft Word for one — hide a closed window and show that same window again when you click the app in the Dock, and macOS switches to the Desktop that window was on before KiwiDesk hears of it (measured 2026-10-13). KiwiDesk does not switch you back: undoing a switch macOS has already made would move you between two Desktops on every reopen ([#1515](https://github.com/KiwiCanopy/KiwiDesk/issues/1515)). An app you quit opens its next window on the Desktop you are on. macOS's own *When switching to an application, switch to a Space with open windows for the application* (System Settings ▸ Desktop & Dock ▸ Mission Control) governs that switch; whether turning it off keeps you on your Desktop for a re-shown window is not measured.

[`new_window`](lua-reference.md#new_window) takes you there too, whatever the app already shows. It finds the app's **File ▸ New Window** by its ⌘N or ⇧⌘N shortcut and a word for "window" in any language macOS ships, because apps expose no other name for that menu item ([#1518](https://github.com/KiwiCanopy/KiwiDesk/issues/1518)). What remains: an app whose New Window has no such shortcut (Claude's "New Session in New Window") is refused with a pill even though it has the item.

A new window of a running app takes you there too when its app
rule sends it to a Space no screen is showing — ⌘N, File ▸ New,
or one the app opens on its own
([#2478](https://github.com/KiwiCanopy/KiwiDesk/issues/2478)).
What remains: in the first 15 seconds after the app's process
starts, its new window takes you along only when a click or key
press came within a second before it, so a window macOS reopens
at login in the same second as an unrelated press takes you
along, and a window a just-launched app opens on its own stays
where the rule files it. A new window that appears before the
window of another app you just opened has arrived stays too.
KiwiDesk tells a new window from one it is only now adopting by
WindowServer's create notification; where that route is
unavailable, only opening the app takes you along. Use
`focus_space` to reach the window when you are left behind.

A popup an app opens while you are opening it moves to the app's
space with you
([#3189](https://github.com/KiwiCanopy/KiwiDesk/issues/3189)).
What remains: a popup that opens before the app comes forward
stays in the space it opened in, and so does every popup of an
open whose window showed before the app came forward. KiwiDesk
ties a popup to an open through the app coming forward, which
macOS reports after such a window.

The [`window_created`](lua-reference.md#events) event reads the
same notification to tell `new` from `existing`
([#2630](https://github.com/KiwiCanopy/KiwiDesk/issues/2630)). An
app whose new windows WindowServer never reports opening has
each of them reported `existing`, half a second late. A window
you open with ⌘N may also have its `window_created` arrive up to
half a second after its `focus_change` (measured 8–10 ms for
TextEdit): KiwiDesk places and focuses the window at once, and only
the event waits for macOS to report the window opening. Listen to
`focus_change` when timing matters. An app too slow to finish
loading when KiwiDesk starts is read a few seconds later; a window
it opens in that time that macOS does not report through
Accessibility is reported `existing` and does not take you along.

Open or Focus asks a running app with **no window at all** for a new one, the way a Dock click does, and it judges "no window" from what it can see ([#1840](https://github.com/KiwiCanopy/KiwiDesk/issues/1840)). A window on another Desktop counts only once KiwiDesk has seen it: on a Mac where the per-Desktop window list cannot be read none does, and anywhere else a window the app opened on a Desktop nobody has shown since does not, so the shortcut sends that reopen anyway. Whether the app then opens a second window beside the one on the other Desktop is the app's own reopen handling. Not observed; reasoned from the mechanism. Switch to the Desktop that holds the window to reach it instead.

With the **Space Bar off**, switching a Space between a layout that shows an App Bar (Monocle, Scrolling) and one that does not moves its windows by the bar strip's depth: [KiwiShelf](lua-reference.md#kiwishelf) reserves its edge only in a layout where a bar draws ([#1517](https://github.com/KiwiCanopy/KiwiDesk/issues/1517); the ruling is in [design decisions](design-decisions.md)). Reserving it in every layout instead would leave an empty strip on screen in every layout that draws nothing there. With the Space Bar on, the strip is reserved in every layout and no switch moves a window.

The same holds, with the Space Bar on, for an App Bar on an edge of its own: its edge is reserved only in the layouts that show it, so switching a Space between Monocle or Scrolling and a layout without an App Bar moves its windows by the App Bar's strip ([#1731](https://github.com/KiwiCanopy/KiwiDesk/issues/1731); the ruling is in [design decisions](design-decisions.md)). Put both bars on one edge and the switch moves nothing again.

Or set the bar not to reserve its strip at all
([`space_bar.set_reserve`](lua-reference.md#space_barset_reserve),
[`app_bar.set_reserve`](lua-reference.md#app_barset_reserve)): it
then draws over the windows and no switch moves one.

The light-`fill_color` glass row above also reaches surfaces that are not bars: the **sticky mark** on its default **Automatic** color, and a sticky color light enough to pin nothing, are unpinned glass too. Over dark window content macOS may draw such a mark's glass dark while its glyph — the system label color under KiwiDesk's Appearance — stays dark. Not observed; reasoned from the mechanism ([#1621](https://github.com/KiwiCanopy/KiwiDesk/issues/1621)). A dark `sticky.set_color` pins the glass dark with a light glyph; `sticky.set_liquid_glass(false)` returns the badge with its disc.

The **floating mark** is unpinned glass on the same terms, with
`floating.set_color` in place of the sticky color.

An update's **Install and Relaunch** leaves the windows in place without checking who signed the new version, unlike `kiwidesk service restart`, which checks ([#930](https://github.com/KiwiCanopy/KiwiDesk/issues/930)). Sparkle has already validated the update, and every KiwiDesk release is signed with the same Developer ID and notarized. If a future release ever changed that identity, macOS would drop the Accessibility permission across the update: the windows would stay where the old version left them, hidden spaces' windows parked off screen, until the permission is granted again and the next launch restores the arrangement.

An in-place restart brings back every size you set, but not what KiwiDesk **learned** about an app's own minimum or maximum size ([#930](https://github.com/KiwiCanopy/KiwiDesk/issues/930)). A layout that had adjusted to such an app may ask for the unadjusted frame once after the restart and settle back when the app refuses it again. A window whose app is still starting when the new process scans comes back as the new process finds it, so a window you had made sticky by hand in such an app may return without it.

**Held Spaces** — those a profile switch kept, with their windows, for the profile it left ([#1507](https://github.com/KiwiCanopy/KiwiDesk/issues/1507)) — come back after KiwiDesk quits, restarts or crashes, but not after a restart of the Mac ([#1646](https://github.com/KiwiCanopy/KiwiDesk/issues/1646)). A held Space names its windows by the ids they had before the restart, which a restart retires, and no restore re-keys a hold: they are placed as on any fresh start, and the held Space would have been empty anyway. A held Space whose windows were closed while KiwiDesk was down ends shortly after launch, once macOS confirms they are gone; on a Mac where KiwiDesk cannot ask macOS which windows exist, such a Space stays in the Space Bar, empty, until the next time KiwiDesk starts, or until you delete it with `delete_space` or reset every setting. With more than one screen, the restart brings back the Space in front of you on the screen that has focus; another screen may come back showing a different one of its Spaces.

A profile that is not loaded keeps the Spaces it remembers for its windows across a KiwiDesk quit, restart or crash, and loses them with a restart of the Mac ([#1802](https://github.com/KiwiCanopy/KiwiDesk/issues/1802)). **General ▸ Files & Reset ▸ Saved window arrangement ▸ Discard** clears what every profile remembers.

A logout and login loses them too, as a restart of the Mac does ([#1385](https://github.com/KiwiCanopy/KiwiDesk/issues/1385)).

The **Play a sound when an action is blocked** setting and the **windows per pile on quit** are app-wide, kept in `gui.json` and in no profile ([#1741](https://github.com/KiwiCanopy/KiwiDesk/issues/1741); the ruling is in [design decisions](design-decisions.md#spaces-profiles--config-ownership)). On the upgrade itself, and when restoring a backup written before that change, the first saved profile loaded lends its values and every other profile's are dropped. Set both on **General** if that profile was not the one whose values you wanted.

With a **Lua-owned** `init.lua`, neither value is read from a profile file any more: `init.lua` is where both are kept ([#1741](https://github.com/KiwiCanopy/KiwiDesk/issues/1741)), and General's two rows are greyed. A setup that relied on a profile's own copy runs at the defaults until `init.lua` calls `set_refusal_sound` and `quit.set_grid_target_depth`.

The four **animation lengths** cross the same way ([#3237](https://github.com/KiwiCanopy/KiwiDesk/issues/3237)): on the update, the first saved profile loaded lends them and every other profile's are dropped, and no Settings row sets one of them alone — call `animations.set_duration`, `set_scroll_duration`, `set_expand_duration` or `set_reveal_duration` from `init.lua`. With a Lua-owned `init.lua` they run at the defaults until it sets them.

Settings sets how fast KiwiDesk animates only through **Animation speed**, whose Very Slow, Slow, Medium and Fast each write one table of six lengths ([#3238](https://github.com/KiwiCanopy/KiwiDesk/issues/3238), [#3254](https://github.com/KiwiCanopy/KiwiDesk/issues/3254); the tables are in the [Lua reference](lua-reference.md#animation-cascade)): the four above, the Space slide's and the KiwiVision fade's. Settings cannot make one motion faster or slower alone; a length of your own is `init.lua`'s, and the preset then shows no speed picked. The KiwiVision **Fade curve** stays in Settings and shapes a fade whose length Settings does not show.

A KiwiVision lens made in Settings fades at the plain KiwiVision length and curve ([#3246](https://github.com/KiwiCanopy/KiwiDesk/issues/3246); the ruling is in [design decisions](design-decisions.md#spaces-profiles--config-ownership)). On the update, and when restoring an older backup, every lens stored in `gui.json` loses its own fade length and curve, and no Settings row sets them again. A lens's own fade is `init.lua`'s, through a [`kiwivision.define_lens`](lua-reference.md#kiwivisiondefine_lens) table, and one already set there stays while `init.lua` owns the setup; moving the setup to Settings drops it, and a lens edited in Settings drops a fade the CLI gave it for the session.

The **shared look** lives in `gui.json`, and a KiwiDesk from before profiles could share a look drops it when it saves that file — a second Mac syncing `~/.config/KiwiDesk` on an older version, say ([#1752](https://github.com/KiwiCanopy/KiwiDesk/issues/1752); the ruling is in [design decisions](design-decisions.md)). Back on this version, the first saved profile loaded lends the shared look again, and a profile that shared a different one keeps it as its own; nothing on screen changes. Set it to share again in **Looks & Animations ▸ Shared look** if it should.

A window with **no title-bar buttons and no accessibility content** that is the first window its app shows — a decoration-less terminal or game window, when the app has just launched — is managed up to three seconds late ([#1785](https://github.com/KiwiCanopy/KiwiDesk/issues/1785)). An app's "shadow" window (Orion's "Orion Preview") is told from such a window by the buttoned window of its own process beside it, and at launch that sibling can list over a second after the shadow, so a lone shell waits for one before it tiles; an app already showing a managed window pays no wait, and no known app ships a real window of that shape. The escape is `float_rules`, which floats the window as soon as it is managed but cannot shorten the wait.

A window that fills its whole screen — a slide show, a borderless-fullscreen game — is left where its app put it and hides both bars while it is in front ([#1787](https://github.com/KiwiCanopy/KiwiDesk/issues/1787)). KiwiDesk tells it from a window you maximise by its missing title bar, so a titled window whose app reports itself as untitled still reads as one when it fills its screen ([#1788](https://github.com/KiwiCanopy/KiwiDesk/issues/1788)). The bars come back at the next focus change, so a window of an app KiwiDesk ignores stepping in front of a show leaves them hidden until then, and a screen-filling window KiwiDesk does not manage keeps them drawn over it.

With Space switches on Slide, a window of an app that is slow
to move — System Settings is the usual one — can land a moment
after the plates have faded, and under a heavily loaded GPU a
window can stay visible for an instant after the slide
([#1956](https://github.com/KiwiCanopy/KiwiDesk/issues/1956)).
KiwiDesk sends each window its move at the press and holds the
arriving ones until the plates land, but when the app performs
the move is the app's.

The same holds with **Step between Spaces (mouse or trackpad)** on
Slide.

A Stack zone, a Track track — the overflow track included —, a
Grid's last track (#2541) or BSP's scrolling line
([#2542](https://github.com/KiwiCanopy/KiwiDesk/issues/2542)),
whose windows do not all fit at their minimums shows only the
windows that do
([When windows no longer fit](lua-reference.md#when-windows-no-longer-fit)).
Each hidden window waits off screen, parked at the screen's
bottom corner like the windows of a Space you are not on, so it
never shows in the zone whatever size its app insists on. A
window scrolling in appears in its slot at once rather than
sliding there, since focusing it raises it over its neighbour.
A tiled sticky window scrolls and hides like any
other, and its sticky mark is not drawn while it is hidden
([#2235](https://github.com/KiwiCanopy/KiwiDesk/issues/2235)).
KiwiDesk cannot read another app's minimum size and learns it
from the sizes the app refuses
([#677](https://github.com/KiwiCanopy/KiwiDesk/issues/677)), and
a hidden window is one focus step away, so it needs no slot of
its own. BSP's line can start beside a fixed window, under
either strategy, and the overflow mark at that end sits
across the gap, covering a few points of that window: the mark
rides the line's edge window, and the gap is narrower than the
mark.

A run fits its windows at `min_window_size`; a shown window whose
app's minimum its slot cannot hold shows a cell plate there, as
in any cell
([#3808](https://github.com/KiwiCanopy/KiwiDesk/issues/3808)).

The focus ring disappears with the desktop when Mission Control
opens and comes back when it closes, in either draw order and
with or without glow
([#1917](https://github.com/KiwiCanopy/KiwiDesk/issues/1917)). A
swipe let go before Mission Control opens leaves the ring drawn
until the swipe ends
([#1921](https://github.com/KiwiCanopy/KiwiDesk/issues/1921)).

That is accepted for now: until Mission Control opens, the swipe
gives KiwiDesk no signal but the raw finger contacts on the
trackpad, which KiwiDesk reads only for its own gesture slots
([#1873](https://github.com/KiwiCanopy/KiwiDesk/issues/1873)),
never for the ring.

With KiwiVision on, the window you move the focus away from stays clear for a split second — about 40–60 ms — after you click or switch, until KiwiDesk hears that the focus moved ([#2103](https://github.com/KiwiCanopy/KiwiDesk/issues/2103)). A floating window shows it most, since it sits on top. macOS reports a focus change through Accessibility only after the window has come forward.

When `init.lua` owns the shortcuts, the shortcuts panel (`⌃⌥K`) lists every chord it registered, but names each one only as well as its source spells it ([#2482](https://github.com/KiwiCanopy/KiwiDesk/issues/2482)). An inline action KiwiDesk knows is listed by name, any other inline body as its raw Lua, and a binding to a named handler or a C function as **Lua function**. A body that reads a variable shows its value only where that value is a string, number or true/false the panel can spell exactly and the file never assigns the name; otherwise the row shows its raw Lua, since the value could not be shown as fact. The panel reads the bindings back once per load, right after `init.lua` runs, so a `bind` or `define_layer` that runs later, from an event hook, is not listed, and while a layer defined that way is active the panel shows the first layer it knows. The chords KiwiHub and the menus print beside an action read the same list, so they now show an `init.lua` chord too. Spelling the action inline — `function() KiwiDesk.focus("left") end` — names the row; **Adopt into Visual Editor…** ([Adopt](user-guide.md#adopt)) moves them into Settings.

A `desc` names such a row too ([Describing a Shortcut](lua-reference.md#describing-a-shortcut)).

A window that an app lifts above the normal window level *after*
KiwiDesk tiled it stays tiled — a player's "float on top" toggle,
or an app that sets a window's level a moment after opening it —
until the window reopens or KiwiDesk restarts
([#2572](https://github.com/KiwiCanopy/KiwiDesk/issues/2572)).
KiwiDesk judges the level once, when it adopts the window, because
Brave lifted its tiled main window to that level each time it came
forward with a site permission prompt open (2026-10-23), and
re-judging it floated and shrank the window on every lift. Float
the window yourself (`make_floating`, or **Float Window** in its
App Bar item's right-click menu) to float it at once; a Float rule
for the app applies once the level drops. While Brave holds its
window at that level, the window also covers any part of the Space
Bar or App Bar that overlaps it — a revealed shelf, a peek — since
the bars sit at the floating window level, below it; they show
again as soon as the prompt closes or Brave loses focus.

A window in the [pocket](lua-reference.md#pocket) cannot be taken
out, or put back, while its app is hidden: the `pocket` command
refuses
([#2446](https://github.com/KiwiCanopy/KiwiDesk/issues/2446)). A
hidden app's windows leave KiwiDesk's tracking, and a window
KiwiDesk does not track cannot be moved. Show the app again —
`⌘-Tab`, a Dock click, its row in KiwiHub's window switcher — and
the pocket answers as before.

:::unreleased
A hidden app's pocket window counts as here on every macOS Desktop
([#4233](https://github.com/KiwiCanopy/KiwiDesk/issues/4233)): with no
other pocket window on the Desktop you are on, `pocket` refuses there
too, and the app's own Pocket key brings the app forward. macOS does
not tell KiwiDesk which Desktop a hidden app's window is on.
:::

:::unreleased
A window left in the [pocket](lua-reference.md#pocket) on another
macOS Desktop is still parked off-screen after KiwiDesk quits: the
quit files a pocketed window back into view only on a Desktop that is
shown ([#4233](https://github.com/KiwiCanopy/KiwiDesk/issues/4233)).
KiwiDesk stops tracking a window when its Desktop leaves the screen,
and a window it does not track cannot be moved. Take the window out of
the pocket before you quit, or start KiwiDesk again and go to that
Desktop: a layout places the window, and a floating Space centres it.
:::

Switching to the app of a window you pocketed — `⌘-Tab`, a Dock
click — within a second of pocketing it leaves the focus on the
parked window instead of taking it out
([#2446](https://github.com/KiwiCanopy/KiwiDesk/issues/2446)).
For that second KiwiDesk reads a focus report for the pocketed
window as the echo of pocketing it, which an app can still send,
and swallows it. Press `⌃⌥P` to take the window out.

The pocket's **Holds** setting moved onto each profile as the
Pocket's Show under Settings ▸ Bars & Pocket
([#2978](https://github.com/KiwiCanopy/KiwiDesk/issues/2978); the
ruling is in [design decisions](design-decisions.md#the-pocket-belongs-to-kiwishelf-2678)).
On the upgrade every saved profile takes a value from it, but a
built-in Standard — what KiwiDesk runs where
[no rung picks a saved profile](user-guide.md#which-profile-loads) —
has no saved file to take one, so it shows the pocket Always. If
Holds was One window, set Pocket to Hidden there and Save.
A profile that crossed from One window shows **Show** with nothing
selected until you choose one, since its Pocket row reads Hidden and
its bars do not. A setup `init.lua` owns has no saved profile to
cross either: one that never called `pocket.set_capacity` showed the
pocket only while it was used, and now shows it Always until
`init.lua` adds `kiwishelf.set_pocket_visibility("hidden")`. A
profile file that would not read at the upgrade keeps the old
setting waiting for its next read only until KiwiDesk next rewrites
its settings file, after which it shows the pocket Always.

An app's own Pocket key ([`pocket_app`](lua-reference.md#pocket_app))
forgets its window when KiwiDesk quits
([#2612](https://github.com/KiwiCanopy/KiwiDesk/issues/2612)): the
quit files the window as the [pocket](lua-reference.md#pocket) files
every pocket window, and the next press of the key opens a fresh
window of the app. Which window a key owns is kept only for a
restart that comes straight back — an update, or `kiwidesk service
restart` — and never written to a profile, so nothing else can hand
it back.

An app whose File menu has no New Window, with its windows all on
another macOS Desktop, opens nothing on its Pocket key: the key
reopens the app, which only brings one of those windows forward, and
for about ten seconds a second press waits for a window that never
comes. The window count KiwiDesk reads sees only the Desktop shown.

A [stack flip](lua-reference.md#stacktoggle_stack_position) lasts
for the session and is filed under the macOS Desktop's own id
([#2771](https://github.com/KiwiCanopy/KiwiDesk/issues/2771)), so a
restart of KiwiDesk, a quit and relaunch, and a screen replug that
makes macOS give a Desktop a new id each put the stack back on its
authored side. A screen plugged in since the last Desktop switch
refuses the flip until you switch Desktops once. To keep a side for
one Desktop, bind a profile with that side to it
([Design Decisions ▸ A stack flip belongs to one Desktop](design-decisions.md#a-stack-flip-belongs-to-one-desktop-2771)).

The sizes a [resize](lua-reference.md#resize) writes are filed
under the same Desktop id and the profile live there
([#2921](https://github.com/KiwiCanopy/KiwiDesk/issues/2921)): a
screen replug that makes macOS give a Desktop a new id returns that
Desktop's Spaces to the override, then the global value. On a
screen plugged in since the last Desktop switch, a resize writes one
set of sizes that every Desktop KiwiDesk cannot name shares; the
first Desktop switch on that screen leaves them behind, and the
Desktop shown uses the override, then the global value, until you
resize again.

Config Issues lists a value `init.lua` sets that the stored config
replaces only where the `init.lua` run changed it
([#3615](https://github.com/KiwiCanopy/KiwiDesk/issues/3615)): the
load compares the settings before and after the run. So a line that
sets a setting to its default, or to the value it already held — one
a profile a Desktop binding loaded since, or the command line, set —
lists nothing. A layout `init.lua` sets for a Space it creates lists
nothing until the next load, and a value a built-in layout replaces,
rather than a profile or `gui.json`, lists nothing either. A row names the file the load
re-applied; a Desktop bound to another profile loads that profile
after, so on that Desktop the screen shows the other profile's value.

:::unreleased
**Move here on a hidden app** can switch to another macOS Desktop
([#4233](https://github.com/KiwiCanopy/KiwiDesk/issues/4233)). KiwiDesk
shows the app again to find its window, and macOS can then go to the
Desktop the window is on. The window stays on that Desktop. macOS does
not tell KiwiDesk which Desktop a hidden app's window is on before the
app is shown. Go back to your Desktop yourself.
:::

A swap with a **minimized window** leaves yours where it is when
the window comes back from the Dock more than five seconds after
the press or floating, when yours left its Space or floats by then,
or when yours refuses to minimize: the window comes back as Move
here would bring it. Minimize yours by hand, or swap again.

A **⌘Tab you press while KiwiDesk raises windows** (the floats behind
a focus change, or a restack of overlapping windows) wins
([#3847](https://github.com/KiwiCanopy/KiwiDesk/issues/3847)). The
window you switched to can be covered for a moment before it comes
back, and floating windows can stay under tiled ones until you next
focus a tiled window. A ⌘Tab back to the app you left, within 300 ms
of a Space switch, stands too once macOS has reported its window.

A ⌘Tab back to the app you left after a Space switch, or after a move
without follow, stands before macOS reports its window too, since
KiwiDesk notes the key press
([#3913](https://github.com/KiwiCanopy/KiwiDesk/issues/3913)). It is
still taken back where the press counts for the app KiwiDesk itself
brings forward, which arrives just after your press, where you hold ⌘
in the macOS App Switcher for more than half a second before you choose, or
where you press while a window you put in the Pocket is still moving.

A ⌘Tab to a window in another area or on another screen also stands
when another app takes the focus before KiwiDesk has followed you
there: an app answering a move by focusing itself, an app
re-reporting its old window, or an app opened in the background
coming forward
([#3857](https://github.com/KiwiCanopy/KiwiDesk/issues/3857)). So
does a ⌘Tab back to the app you left while KiwiDesk gives an empty
Space's keyboard to the desktop.

KiwiDesk still takes the focus back where it cannot tell your switch
from its own raise:

- you switch to a window it is raising at that moment;
- macOS brings your app forward just after the raises end, a few
  milliseconds past KiwiDesk's last look;
- you switch, without a click, to another window of the app it
  focused within the last second;
- another app's window arrives in an empty Space as the raises run;
- macOS has not reported your window when the raises end, and its app
  is the one in front as they began, or one KiwiDesk raised, focused
  or brought forward within the last second. A ⌘Tab just before the
  raises begin, to an app slow to report its window, is such a case.

An app you bring forward with a key press or a click after your focus
keeps the front, so a ⌘Tab just before the raises begin stands even
for an app slow to report its window
([#3859](https://github.com/KiwiCanopy/KiwiDesk/issues/3859)). The
press is still lost where it lands before macOS reports the app
KiwiDesk itself just brought forward for that focus: the press then
counts for KiwiDesk's app, not yours.

Press ⌘Tab again, or click the window. The other way round, an app
that reports an old window late, as KiwiDesk raises another of its
windows, can take the focus to the old one when the two sit in
different areas of a split screen. Why:
[design decisions](design-decisions.md#raise-echo-revert-state-only-and-a-click-is-provenance).

On a Space with nothing to focus, KiwiDesk gives the keyboard to the
**desktop** of that screen, so no hidden Finder window takes what you
type ([#3848](https://github.com/KiwiCanopy/KiwiDesk/issues/3848)).
Clicking Finder in the Dock then goes to its window on another Space;
choosing Finder with ⌘Tab still does nothing while Finder is in front.
Where the desktop does not take the keyboard, KiwiDesk activates
Finder instead, with the limits in the table above. Why:
[design decisions](design-decisions.md#raise-echo-revert-state-only-and-a-click-is-provenance).

Closing the last window of a Space keeps you there when macOS brings
forward an app whose window is on a hidden Space
([#3932](https://github.com/KiwiCanopy/KiwiDesk/issues/3932)). Until
macOS does so, the app you closed the window of stays in front. A
window still visible on another screen or area takes the focus. You
can still land on another Space where:

- you click, or press Return or a ⌘, ⌃ or ⌥ shortcut, between the
  close and macOS bringing the app forward;
- macOS brings the app forward more than three seconds after the close;
- the app hides instead of closing: with ⌘H, or by itself as its last
  window closes, as Discord does;
- the app is slow to let go of its closed window and has another one
  on a hidden Space.

The other way round, KiwiDesk can take a switch of yours for macOS's
own. That happens where you switch away from an app just before it
finishes quitting, or where it closes its last window because you left
it and the app you chose is slow to answer. Click the window, or go to
its Space. An app that a script or another program brings forward
within those three seconds is not followed either, unless it opens a
new window.

:::unreleased
**KiwiHub's clipboard history**
([#4167](https://github.com/KiwiCanopy/KiwiDesk/issues/4167)) rests on
what macOS tells about a copy:

- macOS does not say which app made a copy, so an item carries the icon
  of the app in front at that moment. A copy made in the background, by a
  script or `pbcopy`, shows that app's icon.
- While **Secure Input** is on (a password field has the focus, or
  Terminal's Secure Keyboard Entry is on), no copy from any app is
  kept, since it could be a password. KiwiDesk looks twice a second, so
  it can miss a field that had the focus for only a moment.
- A copy from another device names no app at all. A password copied on
  your iPhone is left out only where the copy is marked as one. Turn off
  **Record copies from other devices** to keep them all out.
- A copy of files keeps where they are, not the files. Once a file is
  moved or deleted, its item can no longer paste it.
:::

:::unreleased
**A tenth Space has no number key in a new setup**
([#4530](https://github.com/KiwiCanopy/KiwiDesk/issues/4530)): `⌃⌥0`
goes through the temporary Spaces. A setup from before keeps its key.
Reach the Space from the Space Bar, or give it a key under **Settings ▸
Shortcuts**.
:::

:::unreleased
**Jump to window does not list every dialog, panel or popup**, and
neither does its **More windows** section
([#4539](https://github.com/KiwiCanopy/KiwiDesk/issues/4539)): many have
no title, and KiwiDesk cannot tell a useful one from a tooltip. Add one
that has a title with a
[KiwiHub window rule](lua-reference.md#kiwihubset_window_rule--kiwihubremove_window_rule),
such as, for an English Chrome's sharing bar,
`kiwihub.set_window_rule("com.google.Chrome", "list", "is sharing")`.
Slack's huddle toolbar while you share your screen stays out even then,
because KiwiDesk ignores that window
([#2069](https://github.com/KiwiCanopy/KiwiDesk/issues/2069)).
Why: [design decisions](design-decisions.md#shortcuts).
:::
