import KiwiDeskCore
import SwiftUI

/// Scrolling layout schematic showing continuous window row and focus anchor
/// (#125, #239, #753).
struct ScrollingSchematic: View {
    let orientation: ScrollingParams.Orientation
    let anchor: ScrollingParams.Anchor
    let slotSize: ScrollSize
    let placement: SpawnPlacement
    /// "Fill the screen when there's room" (#1389, #4619).
    var fillWhenAlone = true
    /// Whether the incoming window joins the focused column.
    var joinsFocused = false
    /// Windows in row including incoming window.
    var windows = LayoutSchematic.defaultWindowCount
    var scale: SchematicScale = .tile
    /// Tour story phase (`SchematicMotion.focus`, #1750).
    var focusStep = 0

    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion
    @Environment(\.schematicRestage) private var restage
    @Environment(\.schematicTellsStory) var tellsStory
    /// The along-axis length the strip last laid out at, which the
    /// spoken label is judged on. The caption reads `fixedAlong`: the
    /// page asks for it outside an installed view
    /// (`LayoutSchematicCenterCaptionTests`).
    @State private var drawnAlong: CGFloat?

    /// Restage animation damping gated by Reduce Motion (#1069).
    private var damping: Animation? {
        reduceMotion ? nil : restage
    }

    /// Monitor share of canvas along scroll axis (`LayoutSchematicScaleTests`,
    /// #753). Never above 1: `cutsWindow` reads on-screen as
    /// on-canvas, so a screen wider than its canvas would announce
    /// canvas-clipped windows as edge cuts.
    var screenFraction: CGFloat { scale == .panel ? 0.6 : 1 }

    /// Whether canvas leaves margins beside monitor for overflow ghosts.
    var hasMargin: Bool { screenFraction < 1 }

    /// Whether to stroke explicit monitor outline
    /// (`LayoutSchematicScaleTests`).
    var drawsMonitorOutline: Bool { hasMargin }

    private var horizontal: Bool { orientation == .horizontal }

    /// The lone-window frame (#1389): one slot, no incoming
    /// window, and no insertion mark to point at.
    var lone: Bool { windows == 1 }

    /// Row slot bounds and incoming window offset relative to focus (#702,
    /// `LayoutSchematicCountTests`, `LayoutSchematicScrollingTests`).
    var row: (slots: ClosedRange<Int>, incoming: Int) {
        guard !lone else { return (0...0, 0) }
        let total = max(2, windows)
        let established = total - 1
        if joinsFocused {
            let focus = (established - 1) / 2
            return (-focus...(established - 1 - focus), 0)
        }
        let placed = SchematicPlacement.splice(
            placement,
            count: established,
            focus: (established - 1) / 2
        )
        return (
            (0 - placed.focus)...(total - 1 - placed.focus),
            placed.incoming - placed.focus
        )
    }

    /// The canvas's inner gap between slots.
    static let slotGap: CGFloat = 3

    /// The slot's span on a `screenLen` screen: the whole screen
    /// for a lone window that fills (#1389,
    /// `LayoutSchematicAloneTests`); a share is the ENGINE's
    /// pitch share (`ScrollSize.resolved`, #1382), so 50% draws
    /// two windows side by side, gaps included; auto and points
    /// are stylised for the mini canvas.
    func slot(screenLen: CGFloat) -> CGFloat {
        guard !(lone && fillWhenAlone) else { return screenLen }
        switch slotSize {
        case .auto:
            return screenLen * (horizontal ? 0.46 : 0.5)
        case .points(let points):
            return screenLen * SchematicMath.slotFraction(points: points)
        case .fraction(let fraction):
            return ScrollSize.fraction(min(max(fraction, 0.12), 0.92))
                .resolved(
                    along: screenLen,
                    gap: Self.slotGap,
                    horizontal: horizontal
                )
        }
    }

    var body: some View {
        SchematicCanvas(
            width: scale.width,
            height: scale.height,
            axLabel: axLabel
        ) {
            GeometryReader { geo in
                strip(geo.size)
            }
            .modifier(StoryClip(clips: tellsStory))
            .animation(damping, value: anchor)
            .animation(damping, value: orientation)
            .animation(damping, value: slotSize)
            .animation(damping, value: placement)
            .animation(damping, value: fillWhenAlone)
            .animation(damping, value: windows)
        }
    }

    /// Layout metrics for continuous scrolling strip.
    struct Metrics {
        var slot: CGFloat
        var step: CGFloat
        var screenStart: CGFloat
        var screenLen: CGFloat
        var focusCenter: CGFloat
        var focus: Int
        var newIdx: Int
        var low: Int
        var high: Int
    }

    func metrics(along: CGFloat) -> Metrics {
        let screenLen = along * screenFraction
        let screenStart = (along - screenLen) / 2
        let placed = row
        let gap = Self.slotGap
        let slot = drawnSlot(screenLen: screenLen)
        let step = slot + gap
        let low = placed.slots.lowerBound
        let high = placed.slots.upperBound
        let newIdx = placed.incoming
        let focus = focusIndex
        // Where the row rests is the ENGINE's answer (#776). A
        // static preview has no pan history, so `follow` is asked
        // from a centred one — the engine's own `.center` rest
        // (#753, #1388).
        let count = high - low + 1
        let rowLength = CGFloat(count) * step - gap
        let focusedPos = CGFloat(focus - low) * step
        let resting = ScrollingLayout.offset(
            anchor: anchor.keepsRowOnScreen ? .center : anchor,
            previous: nil,
            focus: nil,
            along: screenLen,
            size: slot,
            rowLength: rowLength,
            focusedPos: focusedPos
        )
        let viewport =
            anchor.keepsRowOnScreen
            ? ScrollingLayout.offset(
                anchor: .follow,
                previous: ScrollRest(offset: resting),
                focus: nil,
                along: screenLen,
                size: slot,
                rowLength: rowLength,
                focusedPos: focusedPos
            )
            : resting
        let focusCenter =
            screenStart + viewport + focusedPos + slot / 2
        return Metrics(
            slot: slot,
            step: step,
            screenStart: screenStart,
            screenLen: screenLen,
            focusCenter: focusCenter,
            focus: focus,
            newIdx: newIdx,
            low: low,
            high: high
        )
    }

    @ViewBuilder
    private func strip(_ size: CGSize) -> some View {
        let along = horizontal ? size.width : size.height
        let cross = horizontal ? size.height : size.width
        let m = metrics(along: along)
        ZStack {
            Color.clear
                .onAppear { drawnAlong = along }
                .onChange(of: along) { _, now in drawnAlong = now }
            ForEach(m.low...m.high, id: \.self) { i in
                slotView(i, m, along: along)
                    .frame(
                        width: horizontal ? m.slot : cross,
                        height: horizontal ? cross : m.slot
                    )
                    .position(
                        x: horizontal ? center(i, m) : cross / 2,
                        y: horizontal ? cross / 2 : center(i, m)
                    )
            }
            if drawsMonitorOutline {
                outline(m, cross: cross)
            }
        }
    }

    /// Along-axis centre of window `i` (index 0 is the resting
    /// focus).
    func center(_ i: Int, _ m: Metrics) -> CGFloat {
        m.focusCenter + CGFloat(i - m.focus) * m.step
    }

    @ViewBuilder
    private func slotView(
        _ i: Int,
        _ m: Metrics,
        along: CGFloat
    ) -> some View {
        if tellsStory {
            // Every slot a window, hidden by the story's clip: a
            // branch flipping mid-pan would cross-fade (#1750).
            SchematicTile(active: i == m.focus)
        } else if !onCanvas(i, m, along: along) {
            EmptyView()
        } else if i == m.newIdx, joinsFocused, !lone {
            sharedColumn
        } else if i == m.newIdx, !lone {
            SchematicNewWindow(
                badgeAlignment: badgeAlignment(i - m.focus)
            )
        } else if onScreen(i, m) {
            SchematicTile(active: i == m.focus)
        } else {
            SchematicGhostOverflow()
        }
    }

    private func badgeAlignment(_ i: Int) -> Alignment {
        if horizontal {
            return i > 0 ? .bottomLeading : .bottomTrailing
        }
        return i > 0 ? .topTrailing : .bottomTrailing
    }

    /// The focused window and the incoming one in one column.
    @ViewBuilder private var sharedColumn: some View {
        let first =
            SchematicPlacement.splice(
                placement,
                count: 1,
                focus: 0
            ).incoming == 0
        let layout =
            horizontal
            ? AnyLayout(VStackLayout(spacing: Self.slotGap))
            : AnyLayout(HStackLayout(spacing: Self.slotGap))
        layout {
            if first { SchematicNewWindow() }
            SchematicTile(active: true)
            if !first { SchematicNewWindow() }
        }
    }

    /// Whether window `i` overlaps the screen frame.
    private func onScreen(_ i: Int, _ m: Metrics) -> Bool {
        overlap(i, m) > 0
    }

    /// How much of window `i` lies inside the screen frame.
    private func overlap(_ i: Int, _ m: Metrics) -> CGFloat {
        let c = center(i, m)
        let lead = max(c - m.slot / 2, m.screenStart)
        let trail = min(c + m.slot / 2, m.screenStart + m.screenLen)
        return max(0, trail - lead)
    }

    /// Under half a point — the drawing's own quantum — is
    /// neither a drawn cut nor a drawn sliver, on either edge.
    static let cutQuantum: CGFloat = 0.5

    /// Whether the frame drawn at `along` has a window the screen
    /// edge cuts: one showing more than the quantum and less than
    /// its whole (on screen is on canvas, `screenFraction`).
    func cutsWindow(along: CGFloat) -> Bool {
        // Judged on the rest frame: the words describe where the
        // row rests, not a story's passing start (#1750).
        var resting = self
        resting.focusStep = 0
        let m = resting.metrics(along: along)
        return (m.low...m.high).contains { i in
            let shown = overlap(i, m)
            return shown > Self.cutQuantum
                && shown < m.slot - Self.cutQuantum
        }
    }

    /// The Center caption's clause at `along`. A lone window is
    /// never cut by geometry — no slot exceeds the screen — and
    /// the lone sentences are picked before this is asked.
    func drawsCutWindows(along: CGFloat) -> Bool {
        cutsWindow(along: along)
    }

    /// The clause as the view speaks it: judged on the length the
    /// strip DREW, spoken at `.tile` too — never on a length no
    /// scale draws; before the first layout pass, and in a test,
    /// on the scale's own fixed length.
    var drawsCutWindows: Bool { drawsCutWindows(along: judgedAlong) }

    /// The along-axis length the words are judged at.
    var judgedAlong: CGFloat { drawnAlong ?? fixedAlong }

    /// The scale's own along-axis length where it has one — the
    /// canvas less the inset band on both ends.
    var fixedAlong: CGFloat {
        let canvas = horizontal ? scale.width : scale.height
        return canvas - 2 * LayoutSchematic.inset
    }

    /// Whether window `i` reaches canvas (`LayoutSchematicCaptionTests`,
    /// #753).
    func onCanvas(_ i: Int, _ m: Metrics, along: CGFloat) -> Bool {
        let c = center(i, m)
        return c + m.slot / 2 > 0 && c - m.slot / 2 < along
    }

    private func outline(_ m: Metrics, cross: CGFloat) -> some View {
        let center = m.screenStart + m.screenLen / 2
        return RoundedRectangle(cornerRadius: 4)
            .strokeBorder(
                SettingsTheme.ink2.opacity(0.85),
                lineWidth: 2
            )
            .frame(
                width: horizontal ? m.screenLen : cross,
                height: horizontal ? cross : m.screenLen
            )
            .position(
                x: horizontal ? center : cross / 2,
                y: horizontal ? cross / 2 : center
            )
    }
}
