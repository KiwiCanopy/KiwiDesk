---
paths:
  - "Sources/KiwiDeskCore/Clipboard/**"
  - "Sources/KiwiDesk/Jump/*Clipboard*.swift"
  - "Sources/KiwiDesk/Settings/Components/KiwiHub/Clipboard*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Clipboard.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ClipboardCommands.swift"
  - "Sources/KiwiDesk/PanelEntrance*.swift"
  - "Sources/KiwiDeskCore/OS/DesktopKeyPress.swift"
  - "Sources/KiwiDeskCore/OS/PasteKeyPress.swift"
  - "Sources/KiwiDeskCore/OS/KeyPoster.swift"
---

# Clipboard history

Canonical for this subsystem (AGENTS.md §5 indexes it). The product
ruling is #4167's `### Ruling`; this file holds what a change to the
code owes.

- **Create nothing while the feature is off.** No folder, file, key,
  timer or pasteboard read exists before the user turns it on
  (`ClipboardStoreOpenTests` ▸ `closedLeavesNoTrace`).
- **Never log content, a date, a file name or a source app, and log
  no line per copy or per skip** (`ClipboardRecorderTests` ▸
  `quietLog`). The unified log stamps every line,
  so one line per copy records when the user copied. Log a change of
  state and a failure. `ClipboardStore` logs nothing and answers in
  structure; its caller writes the line. `quietLog` sees a normal
  run's lines alone, so the rest is review's.
- **Drop a stored history only for a lost key, another key or an
  index that does not open.** A keychain, a file or a hardware id
  that cannot be read is *unavailable*: refuse every copy and keep
  every file (`ClipboardStoreOpenTests` ▸ `lockedKey`, `noDevice`,
  `unreadableFile`, `freshStarts`). A `try?` around one of those
  reads turns a locked keychain into a lost history. A dropped index
  leaves no `.corrupt` copy, unlike a config file
  (profiles-files.md): a history that cannot be opened serves
  nobody, and a copy would outlive a delete.
- **A closed or unavailable store never answers as an empty one.**
  A new question throws `NotOpen`, as `items` and `tally` do, or a
  caller shows a kept history as gone (`closedNeverReadsEmpty`).
- **Call `record` and `cleanUp` only once the user's settings are in
  force**, after `init.lua` has run. Both evict, and a limit read too
  early deletes what the real one would have kept. An open expires
  and evicts nothing (`openKeepsAll`).
- **A changed stored shape takes a new `ClipboardSeal.format`
  and a crossing.** An index that does not decode is dropped, so a
  renamed key wipes every user's history. `ClipboardFormatTests`
  pins format 1's content and the key derivation as literals; never
  edit one to clear a red. A new `ClipboardKind` or
  `ClipboardBlob.Role` value is a changed shape too: an older build
  reads it as damage and drops the history. A newer format latches
  the store (`newerIndex`).
- **Treat a text's formatting as opaque bytes.** Never parse,
  draw, convert or search it; it goes back to a pasteboard as it
  came. AppKit's HTML reader may load what a copy links to
  (`ClipboardCaptureSeamTests` ▸ `formattingIsOpaque`). Search and
  any view read the plain text.
- **Formatting never costs the text**: too large, refused, not
  written, not handed over or damaged, it goes alone
  (`ClipboardFormattingPasteboardTests`,
  `ClipboardFormattingStoreTests`; no test covers the failed
  write, since no seam fails one file alone). Text and
  formatting are one read, so an app that hangs over its formatting,
  or is still making it when the user copies again, costs that copy
  whole: accepted, since two reads would need two brackets.
- **Find a text again by its plain text alone.** A copy of it with
  formatting replaces the stored set whole, never one type of it; a
  copy without any keeps the set. Either keeps the item's id
  (`ClipboardFormattingStoreTests` ▸ `replaced`, `keeps`).
- **A delete takes the key first, then the contents, then the
  folder**, and a folder still there means the delete is owed
  (`deleteIsOwed`). Delete directly, never through the Trash.
- **Write the list before a file goes, except on a full disk**
  (#4355). The other order costs an undo or a crash its files, so
  only an out-of-space error turns it round, and only for a clear
  and a cleanup (`ClipboardFullDiskTests` ▸ `otherFailure`), where a
  cleanup still leaves an undo its files (`cleanupKeepsTheUndo`).
  Throw `ClipboardStore.Incomplete` while a file, or the old list
  with its text previews, is still there, at a second try too
  (`owed`, `fileStays`), and show what a reopen would
  (`shownAsStored`), which opens on a full disk too (`reopens`), save in a folder that
  lost its Time Machine mark.
  Delete a file through `ClipboardStore.erase`, which remembers the
  ones that stay (`strayStays`).
- **The key is bound to this Mac.** It derives from the keychain's
  secret and the hardware id, so a history copied to another Mac
  with its keychain does not open there. It does not stop someone
  who holds the unlocked keychain and knows that id; claim no more
  in copy or docs. Never write the id, or a hash of it, anywhere.
- **Judge a copy by the read that takes it.** One closure reads the
  count, the marker types, the data and the count again, off the
  main actor through `BlockingCall` (`ClipboardPasteboardTests` ▸
  `marked`, `movedOn`). macOS does not say who copied or when inside
  a tick, so a skip rule holds at the tick before, at this one and
  after the read (`ClipboardWatchTests`, `ClipboardRecorderTests` ▸
  `secureAfterRead`). A rule asked at one of them alone lets a
  password through. The three together still miss an app entered
  and left between two ticks, and one that never comes to the front,
  such as a menu bar panel: claim no more.
- **Let a copy settle before it is read.** Clearing the pasteboard
  moves the count; adding the data and then a marker does not, so a
  read right after the change finds nothing, or a password without
  its mark. The wait and the second look at the markers narrow that
  gap and do not close it (`ClipboardRecorderTests` ▸ `lateData`,
  `ClipboardPasteboardTests` ▸ `lateMark`).
- **A read may never return**, since the app that copied makes its
  data on demand: a newer copy abandons it, and a bounded number may
  hang at once (`ClipboardRecorderTests` ▸ `hungApp`,
  `ClipboardReadTurnTests` ▸ `bound`).
- **Take the change count without recording** at a start and after
  any stretch in which nothing could be recorded
  (`ClipboardWatchTests` ▸ `baseline`, `ClipboardRecorderTests` ▸
  `denied`).
- **A clear whose range reaches now takes the copies not recorded
  yet**: take the change count as a tick does, then cancel the read.
  Never reset the watch there, or a copy made just after the clear is
  lost (`ClipboardClearWaitingTests`).
- **Ask an unavailable history again only at a launch or an act of
  the user**, never on a timer or a tick: a locked keychain may
  answer each ask with a prompt (`ClipboardRecorderTests` ▸
  `lockedKey`, `newerHistory`). **Try Again**, on KiwiHub's side (or ↩
  in its place) and on the Clipboard history card, and
  `clipboard.retry` are that act: call `retryClipboard` from nowhere else
  (`ClipboardCaptureSeamTests` ▸ `startDoors`,
  `ClipboardSideModelTests` ▸ `retry`). A config reload never opens
  the history, save the first clean one after a launch whose
  `init.lua` failed (`ClipboardOverridesTests` ▸ `reloads`,
  `failedLaunch`).
- **Record a copy from another device only where
  `ClipboardSettings.recordsRemoteCopies` is on.** Judge it by its
  types at every point the markers are, before its data is asked
  for, since asking may fetch it from the other device, and once
  more before it is kept (`ClipboardPasteboardTests` ▸ `remote`,
  `remoteAnywhere`, `ClipboardRemoteCopyTests`). File it under no
  app, since the one in front did not make it. The app skip list
  cannot see the app on the other device, though a skipped app in
  front here still skips the copy; only its own markers tell a
  password. Say so in the setting's help and in the docs, since one
  copied on an iPhone may carry none.
- **Put a history item on the pasteboard only through
  `ClipboardRecorder.pick`**,
  which notes its own count, or a pick is recorded as a copy
  (`ClipboardRecorderTests` ▸ `pick`).
- **Change the list through `ClipboardRecorder` alone**, never the
  store (`ClipboardCaptureSeamTests` ▸ `oneDoor`), so `onChange`
  tells every reader. It fires for a real change only and carries no
  content (`ClipboardActsTests` ▸ `signal`, `noChange`).
- **Press ⌘V only from `ClipboardRecorder.paste`** (`oneDoor`), **and
  ask every condition after its wait** (`ClipboardPasteTests` ▸
  `stops`): a press one window off pastes a copied text into the
  wrong app. Any doubt presses nothing and leaves the item on the
  pasteboard. Say that ⌘V was pressed, never that something was
  pasted: no app answers. The key event is `KeyPoster`'s,
  so a change to its source, flags or tag is a change to the paste.
- **Bracket KiwiHub's side with `enter` and `leave`.** Every text a
  search opened, and every deleted item's file kept for the undo,
  belongs to that session and goes with it, whichever way it ends;
  hold none anywhere else (`ClipboardActsTests` ▸ `ends`, `undo`,
  `ClipboardSearchTests` ▸ `overBudget`). An open sweeps the files a
  crash left (`crash`). The panel's rows go once it is off the
  screen, through `JumpModel.dropClipboard`
  (`ClipboardSideModelTests` ▸ `bracket`).
- **Paste for KiwiHub from `PanelPresence.onOrderOut`**, never from
  the dismiss: until the panel is off the screen it is the window a
  ⌘V may reach (`ClipboardSideRenderTests` ▸ `wiring`,
  `PanelOrderOutTests`).
- **Drop an answer that comes back for another query, list or
  opening, and let no key act on a row until the rows for what was
  typed are there** (`ClipboardSideModelTests` ▸
  `pickWaitsForTheQuery`, `actsRefuseAnOldRow`, `newerQueryWins`): the
  row on screen before is not the one the user means. ⌘1–9 alone act
  at once, each drawn on the row it names. Run an act
  through `JumpModel.askClipboard`, which compares the opening
  (`ClipboardSideModelTests` ▸ `lateDelete`).
- **Search a copied text through `ClipboardTextSearch`, never
  `JumpSearch.nameMatch`**, which takes about 0.3 s for one megabyte
  and cannot be cancelled inside it. It has to find the same, save
  what its own doc names: put a script or a folding it has not met
  into `ClipboardTextSearchTests` ▸ `parity` (see also `stops`,
  `refusals`).
- **Search in the order the list draws**, favorites first: a long
  search shows its first rows before it ends, and a row that moved
  would put another item under ↩ and ⌘1. A new group of the list, or
  another place for one, changes the search too
  (`ClipboardSidePartsTests` ▸ `searchOrder`).
- **Judge a copied file by its stored location while filtering or
  building rows, and never ask the disk there** (#4640): the list is
  built on the main actor, a network volume may hang, macOS may put up
  a folder question, and a file that is gone would lose its type
  (`ClipboardFileTypeTests` ▸ `byName`, whose files do not exist).
- **Start the side's search through `JumpModel.searchClipboard`
  alone**, which ends the one before it: of two answers the older
  could come last and undo a delete on screen
  (`ClipboardSidePartsTests` ▸ `changedMeanwhile`).
- **Count an offset into copied text in UTF-8, never in characters**:
  a mark joins the character ahead of it once two parts are put
  together, and an offset past the end stops the app
  (`ClipboardSearchTests` ▸ `joined`).
- **A settings file that does not read is unavailable, never off.**
  Only one that reads as off finishes a delete, and turning off
  stores that first (`unreadableSettings`, `turnOff`). On a full disk
  it removes the file instead, unless that says off already
  (`ClipboardFullDiskSwitchTests` ▸ `storedOffStays`), and stores
  "off" as soon as it fits, before or after the delete; until that
  lands only this run remembers it, and a quit before then reads as
  unreadable settings. Once the file is gone, let no failed write
  stop the delete (▸ `offUnmarkedWithRoom`). Ask what the
  settings say through `ClipboardRecorder.readStored`, since a bare
  read of the file misses that off (▸ `offOwed`). A changed shape
  bumps `ClipboardSettingsFile.format` and owes a crossing.
- **Write `ClipboardRecorder.stored`, never `settings`.** `settings`
  has this session's values over it, and one of those in the file
  outlives the `init.lua` line that set it (`ClipboardOverridesTests`
  ▸ `neverStored`). A new setting takes an override or a named
  exemption there (`parity`).
- **A failed `init.lua` keeps the overrides it found**, and at a
  launch, where there are none to keep, nothing opens until a load
  runs clean (`loads`, `failedLaunch`). Falling back to the stored
  limit deletes what a higher one kept, and records from an app the
  user listed.
- **Never turn on over a history whose delete is owed**: it would
  come back (`ClipboardSwitchTests` ▸ `deleteOwed`). Ask
  `ClipboardRecorder.owesDelete`, never `isOn`, and keep
  `adoptStored` where the recorder is made: Settings may be open
  before any launch (`ClipboardStoredTests` ▸ `beforeLaunch`). A
  history without its file is unreadable, not owed (`fileGone`).
- **`KiwiCore.stop()` stops the recording too**, a lost
  Accessibility grant included; the history stays.
- **A machine folder names its own key**, so a test desk never
  reaches the owner's; tests take `FakeClipboardKeys`
  and a pasteboard of their own (`ClipboardKeychainSeamTests`,
  `ClipboardCaptureSeamTests`).
- **Ask in Settings before anything there deletes** (#4167 ▸ Ruling:
  asking before a limit deletes). Give a control that can delete a case
  of `ClipboardQuestion`, raise it through `askClipboard` (set
  `question` directly only where nothing is counted), and call Core's
  door from `answerClipboard`. Two buttons call a door unasked and no
  new one may: Try Again on a delete still owed, and Save Settings
  Again, which writes back settings this run has read. Where
  `KiwiCore.knowsClipboardSettings` is false they are only the
  defaults, so ask, and draw no value (`neverRead`). A count that is nil is
  asked about, never read as zero (`ClipboardHistoryPageTests` ▸
  `changeAsks`, `changeUnreadable`, `turnOffAsks`). Show the value Core
  holds meanwhile, never the pick. The Clear sheet is its own question,
  and one scope serves its count and its clear (`clear`). Drop a question,
  counted or still counting, when the page or the window closes
  (`leaving`). Make a change on the settings this run knows, never
  on what the file says by then: an edit by hand would bring its shorter
  time along unasked (`fileMoved`). Only a launch and Try Again take up
  such a file, as the user left it (`readsAgain`).
- **Keep the Clipboard switch out of `KiwiHubSides`' stored value and
  live under a Lua-owned config** (`ClipboardHistoryPageTests` ▸
  `turnOn`, `luaOwned`): `gui.json` syncs, and Settings has no other
  switch for the history.
- **Give whatever Settings does here a `clipboard.*` verb**, listed in
  `APIReference.destructive` where it can delete
  (`ClipboardCommandTests` ▸ `marks`). Let an act run only where the user
  asks for it now, and decide that by who runs the Lua code
  (`ClipboardRecorder.luaOrigin`), never by whether a load is under
  way: its events come long after it. A line of `init.lua` sets for the
  session, a callback neither acts nor sets, and all else saves
  (`body`, `eventCallback`, `execCallback`, `userAct`). A new door into
  Lua is a callback until it is a press
  (`ClipboardCaptureSeamTests` ▸ `luaOrigins`).
- **Answer a command with a state and the settings alone**: no item,
  count, size or date of a copy, since a count per range tells when the
  user copied (`currentKeys`). Log a refused one without its arguments
  (`quietFailure`).
