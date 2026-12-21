---
paths:
  - "Sources/KiwiDesk/**"
---

# GUI: SwiftUI traps

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## SwiftUI traps

- **Every child of a `ViewThatFits` carries an id distinct from its
  siblings'**, so candidates built from more than one `ForEach`
  come from one list with one id space, or SwiftUI stops the
  process ("child view IDs must be unique", #3271). A new fit
  ladder with more than one candidate list takes a hosting-view
  render test, as the Windows footer's does
  (`JumpFooterRenderTests` ▸ `windowsFooterLaysOut`).
- **A field that keeps its typing local commits through the one
  `commitsOnSave`** (#2584) — Return, losing focus, and a commit
  request, which `commitFocusedField()` posts and the focused field
  answers before the post returns; a field with a focus state and
  a text field that commits only through its own confirm is named
  in that census's exemptions. A reader of the draft that a value
  still being typed must reach — a Save, the quit and close gates,
  the discard gate, a copy to the sync folder — asks for the commit
  first, and the request goes out once per chain of calls, so a gate
  and the leave it calls may both ask (`CommitsOnSaveOnceTests`).
  ⌘S lives on the Settings root, mounted
  and enabled whatever the draft, since a typed value can be the
  one edit (`CommitsOnSaveCensusTests`, `SaveCommitsFocusedFieldTests`).
- **Such a field takes an outside change of its value through
  `FieldBuffer.follows`, never a bare `!focused`** (#3098): a
  focused buffer still showing what it last took follows, or a
  live change stays hidden and the blur writes the old value back
  (`FieldBufferTests` ▸ `sitesReadTheVerdict`, a sweep).
- **An `NSViewRepresentable` hosting editable AppKit text writes
  SwiftUI's value into the view only through a check that drops
  the view's own late echoes, and keeps the selection when it
  writes** (#2768). An update can carry a body some keystrokes
  behind the view's own typing (measured in the Lua binding
  editor popover, 2026-10-29); a bare `string =` then moves the
  caret and scrambles fast input. The representable also hands
  its coordinator the current binding on every update
  (`LuaSourceEditorCaretTests`).
- **A row drawn `.equatable()` so a draft write can skip it
  observes nothing, and its body draws only the value it compares**
  (#2783): read what the body draws once, at init, into one
  synthesized-`Equatable` value. A `Binding` it holds stays boxed out
  of SwiftUI's sight, and it must find its rows when called, since a
  skipped render keeps the last binding that drew
  (`NavRowRenderSeamTests`, `NavRowEqualityTests`).
- **A text view that offers search takes ⌘F itself, never
  through a main-menu Find item** (#3286): a Find item would
  join the chords a key panel hands to the main menu. The view
  answers ⌘F, ⌘G and ⇧⌘G with its find bar's own actions, as
  `LicenseTextFinding` does (`LicenseSheetTests`).
- **Cursor changes use `NSCursor.set()`, never push/pop.** A view
  removed under the pointer (a link that deletes itself, a row
  rebuilt by rename) never delivers the balancing
  `onHover(false)`, and hover interleaved with a drag gesture pops
  the wrong entry — a cursor stack cannot balance. Bit the spaces
  drag handle and the link-hover modifier.
- **Keep `body` a shallow container.** A long modifier chain with
  conditional `background` / `overlay` closures, or
  `+`-concatenated string literals inside one `body` expression,
  can exceed the type-checker's budget — and the failure is
  machine-dependent: it compiles locally but dies on the slower CI
  runner ("unable to type-check this expression in reasonable
  time"), so the local verify gate does not catch it. Extract
  chained subviews into private computed properties / funcs and
  hoist concatenated strings into constants. Bit
  `KeyRecorderField`.
- **An `NSAlert` whose Cancel is the default runs through
  `CancelDefault`** (#2826), never a hand-moved Return: NSAlert
  gives Escape to Cancel through that button's key equivalent, so
  `cancel.keyEquivalent = "\r"` silently takes Escape away
  (measured 2026-10-31). The door moves Return and watches Escape
  for the alert's life, as a sheet or app-modal
  (`CancelDefaultTests` ▸ `noHandSpelledDefault`,
  `sitesTakeTheDoor`).
- A view `.disabled()` on a `.menu` `Picker` is **unreliable** —
  it blocks selection but won't grey. Never make it the sole gate
  on a side effect; guard the setter too, and grey the picker
  rather than the row so a `?` affordance stays live.
- **An `NSMenu` that greys a row for a reason of its own turns
  auto-enabling off, and then every row states `isEnabled`.**
  AppKit re-enables at display time any item whose target
  responds to its action (observed on macOS 26.6.1,
  2026-08-12), so a row that WORKS cannot be dimmed while
  `autoenablesItems` is on — which is what the quick menu
  needs during boot (#802) and what a Space chip's Layout menu
  needs for its Keep row (#68, #1518). The cost is the other half
  of the switch: a nil-action row is no longer disabled for free,
  so an unstated `isEnabled` ships an enabled-looking context
  line — and a **submenu parent** is one of those rows, its nil
  action being what opens the child.
  **The flag is per `NSMenu` and does not inherit**, so a builder
  that nests menus turns it off on every one it constructs, not
  only the outermost: a nested menu left on auto-enabling
  re-enables at display time exactly the rows the switch was
  thrown to keep dim. `QuickMenuBootRowTests` holds the quick
  menu's rows and `BarMenuTests` ▸ `menuShape` the bar menus'
  flag at every level; `LayoutMenuEnablementScanTests` pairs each
  constructed row in a `QuickMenuBuilders.checked` file to its
  own `isEnabled` statement (never a per-file total, which a
  `guard-prover` round forged) and derives the flag count from
  the `NSMenu()` count, so a nested menu there that skipped it
  reds.
- **A borderless `Menu`'s title must fit before AppKit draws it.**
  AppKit draws that title itself, in the control font, and ignores
  a SwiftUI `.frame`, `.truncationMode` or `.font` on the label
  (rendered 2026-11-17, #3415). A title that must fit a width
  arrives pre-fitted, measured in the drawn font, as the App Rules
  scope cell's does (`AppRuleScopeFit`; `AppRuleScopeCellTests` ▸
  `measuresTheDrawnFont`); a truncation modifier on such a label
  is dead code.
- **Modifiers on a bare `ForEach` apply PER CHILD, never to the
  run.** A container that hands a `ForEach` straight to its
  chrome (a background well, padding, a border) stamps that
  chrome onto every child — the Motion drawer shipped every
  toggle, a caption and a lone divider each in its own sunken
  well. Wrap the content in a `VStack` (or another single view)
  before applying the chrome; `SettingsDisclosure`'s interior
  states the mechanism at the seam.
