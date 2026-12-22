---
paths:
  - "Sources/KiwiDeskCore/OS/WMBridge*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Accessors*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyReach*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Gather*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveRoute*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopIdentity*.swift"
---

# The WMBridge wrapper

Part of [os-private-apis.md](os-private-apis.md), which holds the
family's shared rules and its index.

## The WMBridge operation classes (#884/#889)

SkyLight's `SLSBridged*Operation` classes are an ObjC surface,
not C symbols, so the `dlsym` discipline extends to them as
class lookup. Present on macOS 26.6.1 (25G76, observed
2026-08-18); no earlier build has been probed, so no doc names a
first version. Gate on `WMBridge.isAvailable`, which needs a
bridged read to ANSWER, never on a class resolving: 27.3 resolves
every class and refuses every operation (#3931, below).
Every one of the following binds whoever touches them:

- Resolve a class by name at runtime, `NSClassFromString`
  after the framework's `dlopen`, and treat a nil lookup as
  **the capability being absent** — every entry point answers
  nil or false, none traps, and a result object that no longer
  declares the key being read answers nil too (`WMBridgeTests`
  ▸ `absentCapabilityDegrades`, `missingKeyDegrades`; #889
  item 8 proved the nil on device against three fake names
  with the real class as the control). Never declare the class
  in Swift or ObjC to link against it.
- Reach the bridge ONLY through `WMBridge`
  (`OS/WMBridge*.swift`). The bridge's strings —
  `WMBridgeSeamTests`' needles, the class prefix and the
  dispatch selector among them — are each spelled once, in the
  wrapper's core file, which that suite pins by exact count
  across both source trees; a full class name anywhere else is
  a hit, because the wrapper joins the prefix to short
  operation names at lookup.
- **macOS 27.3 closed the bridge; never route around it through
  `invokeFallback` (#3931).** WindowManager rejects every bridged
  operation (`Rejecting bridged window management operation` in its
  log), so `performWithWMBridgeDelegate` answers nil.
  `invokeFallback` sends the request to the WindowServer directly.
  Probed 2026-12-15 on 26C62, and read back: the reads answer and
  the caller's own window moves, but another app's window stays
  (also from a signed, Accessibility-trusted caller), a Desktop's
  values are not written, and a switch moves the pointer while the
  hide does nothing, which is #1023's half-switch. So an answering
  fallback read must not make `isAvailable` true
  (`WMBridgeTests` ▸ `availabilityNeedsAnAnsweringDelegate`). Re-probe the
  foreign move and the hide on a later macOS before adopting it.
- **Performed is not applied.** An asynchronous operation
  returns void; a synchronous one returns a result object even
  when the WindowServer silently declined — edge reservation
  performed under every mask and moved nothing (#889 item 6),
  and `CopyManagedDisplaysOperation` performs and answers nil
  (26.6.1, observed 2026-08-25). A caller verifies a write by a
  re-query or by state it owns, and never by the wrapper's
  return value. The census the re-query reads stays
  `NativeSpaces`' — one reader of the display/spaces model.
- **Multi-membership is not available: `AddWindowsToSpaces`
  performs and applies NOTHING (#1145).** Device-probed
  2026-09-01 on macOS 26.6.2 — our own window and a foreign
  app's, every argument shape (`NSArray` of `NSNumber`, `NSSet`),
  against every non-current Desktop — and verified against the
  compositor's own on-screen census (`CGWindowListCopyWindowInfo`
  plus `SLSGetActiveSpace`): the operation reports performed
  every time and the window is present only on the Desktop it
  physically lives on. #889 item 5's "visual truth test" that
  read as working was the #1023 gesture-compositing artifact —
  both Desktops render at once for ~1 s of a swipe — and a
  pointer-write switch does not reproduce it; the same item's
  finding that `CopySpacesForWindows` never reports a second
  Desktop still stands, and is now explained rather than a lie.
  So a caller asserts no second membership and keeps no ledger
  of one; the wrapper's `addWindows`, `removeWindows` and
  `spaces(for:)` stay as the re-probe surface with no
  production caller but the `self_test` read of `spaces(for:)`
  (#1889), and a new call site reds in
  `WMBridgeSeamTests`' per-file spelling map. **The MOVE
  (`MoveWindowsToManagedSpace`) is the one membership write
  applied cross-app** — `move_to_desktop` ships on it, and
  sticky reach CARRIES on it at each Desktop switch
  ([state-and-layout-sticky-fullscreen.md](state-and-layout-sticky-fullscreen.md)). A future macOS
  that applies the ADD earns a re-probe with the census as the
  witness, never a re-read of item 5.
- The bridge dispatches only while **AppKit is genuinely
  loaded** (#884's bisection): free in the app, binding on
  every harness — under `swift test` every bare read answers
  the deaf false and `isAvailable` caches it for the process.
  So a test reaches `WMBridge` only through
  `classResolverOverride` (`WMBridgeSeamTests` ▸
  `testsReachTheBridgeThroughTheSeam` refuses a test file that
  spells `WMBridge.` without it), and a CONSUMER in `Sources/`
  reads the bridge at a wiring site listed in that suite's
  `allowed` map — a stored value the GUI consumes, never a read
  inside a view `body` — so a GUI suite rendering the view
  cannot reach the live bridge through it unseen. Proving the
  bridge on a device means a standalone binary with AppKit
  genuinely linked (#889's recipe); the repo carries no script
  for it.
- `WMBridge.isAvailable` is the capability predicate a GUI
  gate reads — true only when a synchronous read ANSWERS, not
  merely when the class resolves (`WMBridgeTests` ▸
  `availabilityNeedsAnAnsweringDelegate`); what a gated surface
  does with a false is `gui.md`'s.
- No Accessibility trust is needed for any bridge operation
  (#889 item 2); do not add a permission prompt for one.
