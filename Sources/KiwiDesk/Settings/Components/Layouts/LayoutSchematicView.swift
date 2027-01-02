import KiwiDeskCore
import SwiftUI

/// Renders schematic visualization for any LayoutMode and configuration.
struct LayoutSchematicView: View {
    let mode: LayoutMode
    let settings: TilingSettings
    let windows: Int
    let scale: SchematicScale
    /// A tour story's phase (#1750); every other surface rests.
    var motion: SchematicMotion = .rest
    @Environment(\.schematicPalette) private var palette

    /// Resolved focus ring highlight color for schematic preview.
    private var focusStroke: Color? {
        Self.focusStroke(settings, on: palette)
    }

    /// The focus ring's colour on a schematic: the configured
    /// focused colour, or none where borders are off or the
    /// colour sinks into the dark plate. On the light plate it is
    /// the paint's own `focus`, which holds there (#3041).
    /// Shared with the story canvas.
    static func focusStroke(
        _ settings: TilingSettings,
        on palette: SchematicPalette?
    ) -> Color? {
        let style = settings.borderStyle
        guard style.enabled else { return nil }
        if let ring = palette?.focus { return ring }
        if palette != nil,
            !DeskPlate.plateLegible(
                style.focusedColor,
                on: DeskPlate.darkGround
            )
        {
            return nil
        }
        return Color(kiwiHex: style.focusedColor)
    }

    var body: some View {
        schematic.environment(
            \.schematicFocusStroke,
            focusStroke
        )
    }

    @ViewBuilder private var schematic: some View {
        switch mode {
        case .bsp: bsp
        case .stack: stack
        case .scrolling: scrolling
        case .grid: grid
        case .monocle: monocle
        case .track: track
        case .floating: floating
        }
    }

    /// The sentence that says what the drawing shows, for the page to
    /// set beside it. Never spoken: the drawing's label says it.
    var caption: String {
        switch mode {
        case .bsp: bsp.caption
        case .stack: stack.caption
        case .scrolling: scrolling.caption
        case .grid: grid.caption
        case .monocle: monocle.caption
        case .track: track.caption
        case .floating: floating.caption
        }
    }
}

/// Each layout's drawing under these settings.
extension LayoutSchematicView {
    private var bsp: BspSchematic {
        BspSchematic(
            splitRatioH: settings.bsp.splitRatioH,
            splitRatioV: settings.bsp.splitRatioV,
            strategy: settings.bsp.strategy,
            placement: settings.bsp.newWindowPlacement,
            windows: windows,
            scale: scale
        )
    }

    private var stack: StackSchematic {
        StackSchematic(
            masterCount: settings.stack.masterCount,
            masterRatio: settings.stack.masterRatio,
            masterOrientation: settings.stack.masterOrientation,
            stackPosition: settings.stack.stackPosition,
            placement: settings.stack.newWindowPlacement,
            fillWhenAlone: settings.stack.fillWhenAlone,
            windows: windows,
            scale: scale
        )
    }

    private var scrolling: ScrollingSchematic {
        ScrollingSchematic(
            orientation: settings.scrolling.orientation,
            anchor: settings.scrolling.anchor,
            slotSize: settings.scrolling.slotSize,
            placement: settings.scrolling.newWindowPlacement,
            fillWhenAlone: settings.scrolling.fillWhenAlone,
            joinsFocused: settings.scrolling.sharedTracks
                && settings.scrolling.newWindow == .focusedTrack,
            windows: windows,
            scale: scale,
            focusStep: motion.focus
        )
    }

    private var grid: GridSchematic {
        GridSchematic(
            columns: settings.grid.columns,
            rows: settings.grid.rows,
            type: settings.grid.type,
            fillEmptyCells: settings.grid.fillEmptyCells,
            autoSize: settings.grid.autoSize,
            splitDirection: settings.grid.splitDirection,
            placement: settings.grid.newWindowPlacement,
            windows: windows,
            scale: scale
        )
    }

    private var monocle: MonocleSchematic {
        MonocleSchematic(
            orientation: settings.monocle.orientation,
            hideStyle: settings.monocle.hideStyle,
            maximizes: settings.maximizesWindows(in: .monocle),
            windows: windows,
            scale: scale,
            arrival: motion.arrival
        )
    }

    private var track: TrackSchematic {
        TrackSchematic(
            axis: settings.track.axis,
            newWindow: settings.track.newWindow,
            placement: settings.track.newWindowPosition,
            limit: settings.track.limit,
            autoTracks: settings.track.autoTracks,
            windows: windows,
            scale: scale
        )
    }

    private var floating: FloatingSchematic {
        FloatingSchematic(
            windows: windows,
            scale: scale,
            drag: motion.drag
        )
    }
}
