---
paths:
  - "Sources/KiwiDeskCore/OS/DisplayArrangement*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenShift*.swift"
---

# macOS's Displays arrangement

Part of [os-private-apis.md](os-private-apis.md), which holds the
family's shared rules and its index.

- **macOS's Displays arrangement is written only on the user's
  yes, and only through `TilingEngine.writeArrangement` (#2756).**
  The write is public CoreGraphics and lands `.permanently`, so it
  outlives the process: nothing writes it at launch, on a screen
  change or after sleep, and a new writer goes through that seam,
  which `makeTestCore` pins to a refusal beside `readArrangement`
  (`ScreenShiftEdgeTests` ▸ `doorsTakeTheSeams`). A write is
  verified by re-reading the bounds, as
  [os-private-apis.md](os-private-apis.md) asks of a SkyLight write.
