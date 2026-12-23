---
paths:
  - "Sources/KiwiDeskCore/Clipboard/**"
---

# Clipboard history

Canonical for this subsystem (AGENTS.md §5 indexes it). The product
ruling is #4167's `### Ruling`; this file holds what a change to the
code owes.

- **Create nothing while the feature is off.** No folder, file, key,
  timer or pasteboard read exists before the user turns it on
  (`ClipboardStoreOpenTests` ▸ `closedLeavesNoTrace`).
- **Never log content, a date, a file name or a source app, and log
  no line per copy or per skip.** The unified log stamps every line,
  so one line per copy records when the user copied. Log a change of
  state and a failure. `ClipboardStore` logs nothing and answers in
  structure; its caller writes the line. Nothing scans for this, so
  it is review's.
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
  edit one to clear a red. A newer format latches the store
  (`newerIndex`).
- **A delete takes the key first, then the contents, then the
  folder**, and a folder still there means the delete is owed
  (`deleteIsOwed`). Delete directly, never through the Trash.
- **The key is bound to this Mac.** It derives from the keychain's
  secret and the hardware id, so a history copied to another Mac
  with its keychain does not open there. It does not stop someone
  who holds the unlocked keychain and knows that id; claim no more
  in copy or docs. Never write the id, or a hash of it, anywhere.
- **A machine folder names its own key**, so a test desk never
  reaches the owner's; tests take `FakeClipboardKeys`
  (`ClipboardKeychainSeamTests`).
