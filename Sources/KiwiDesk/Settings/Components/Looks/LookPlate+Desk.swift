import KiwiDeskCore
import SwiftUI

/// The desk inside a look's picture (#1740): three whole windows
/// at the look's gaps through the one gap remap, the centre one
/// focused. The ground shows through the side windows,
/// ringed only while the draft draws unfocused rings.
struct LookDesk: View {
    let plate: LookPlate

    private var settings: TilingSettings { plate.settings }

    var body: some View {
        let gaps = settings.gapsGlobal
        let inner = gap(gaps.inner.horizontal)
        GeometryReader { well in
            let room = max(0, well.size.width - inner * 2)
            HStack(spacing: inner) {
                side.frame(width: room * Self.sideShare).zIndex(1)
                focused
                side.frame(width: room * Self.sideShare).zIndex(1)
            }
        }
        .padding(.horizontal, gap(gaps.outer.left) + inset.width)
        .padding(.top, gap(gaps.outer.top) + inset.height)
        .padding(.bottom, gap(gaps.outer.bottom) + inset.height)
        .padding(reserve.edges, reserve.depth)
    }

    /// The ground fading to its quiet tone round the window, so the
    /// ring keeps 3:1 beside it (`LookGroundTests` ▸
    /// `ringReadsOnTheGround`): whole for a thin band, since a shadow
    /// is half gone at its very edge, then away in stacked shadows.
    private var quiet: some View {
        let tone = LookGround.quiet(settings, plate.pattern)
        let radius = plate.size.height * 0.05
        return shape.fill(tone)
            .padding(-2 * plate.size.desk)
            .shadow(color: tone, radius: radius)
            .shadow(color: tone, radius: radius)
            .shadow(color: tone, radius: radius)
    }

    /// The window's shadow; on a light ground it would only dirty it.
    private var shadow: some View {
        shape.fill(SettingsTheme.visionVeil)
            .shadow(
                color: SettingsTheme.visionVeil.opacity(0.6),
                radius: plate.size.height * 0.07,
                y: plate.size.height * 0.02
            )
    }

    private var onLight: Bool {
        plate.picture?.isLight ?? (plate.pattern?.isLight == true)
    }

    /// Room the windows leave round them, beyond the look's own
    /// gaps, so the ground shows (#3927).
    private var inset: CGSize {
        CGSize(
            width: plate.size.height * (plate.size == .tile ? 0.05 : 0.11),
            height: plate.size.height * 0.05
        )
    }

    /// The strip a lone pocket keeps clear on its edge.
    private var reserve: (edges: Edge.Set, depth: CGFloat) {
        let depth = plate.lonePocketDepth
        switch plate.pocketReserve {
        case .top: return (.top, depth)
        case .bottom: return (.bottom, depth)
        case .left: return (.leading, depth)
        case .right: return (.trailing, depth)
        case nil: return ([], 0)
        }
    }

    /// Each side window's share of the row, the focused one the
    /// rest.
    private static let sideShare: CGFloat = 0.22

    /// A gap on the picture: the gaps diagram's remap at the
    /// plate's size.
    private func gap(_ real: CGFloat) -> CGFloat {
        GapPreviewScale.mini(real) * Self.gapShare * plate.size.desk
    }

    /// The gaps diagram's mini screen against this plate.
    private static let gapShare: CGFloat = 0.3

    private var shape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: settings.borderStyle.cornerStyle == .square
                ? 0 : 3 * plate.size.desk
        )
    }

    private var focused: some View {
        ZStack {
            if plate.picture == nil { quiet }
            if !onLight { shadow }
            plate.focusGlow(shape)
            shape.fill(SettingsTheme.lookWindow)
            lines
            plate.focusRing(shape)
        }
    }

    /// Darkened glass on a dark ground, paper on a light one, so the
    /// focused window stands out by lightness, never hue alone.
    private var side: some View {
        shape.fill(SettingsTheme.visionVeil.opacity(onLight ? 0.08 : 0.35))
            .overlay(
                shape.fill(
                    SettingsTheme.lookWindow.opacity(onLight ? 0.6 : 0.2)
                )
            )
            .overlay(
                shape.strokeBorder(
                    onLight
                        ? SettingsTheme.visionVeil.opacity(0.35)
                        : SettingsTheme.lookWindow.opacity(0.5),
                    lineWidth: 0.5 * plate.size.desk
                )
            )
            .overlay {
                if settings.borderStyle.unfocusedEnabled {
                    shape.strokeBorder(
                        Color(kiwiHex: settings.borderStyle.unfocusedColor),
                        lineWidth: max(1, plate.ringWidth * 0.5)
                    )
                }
            }
    }

    /// A window's placeholder lines: a title line and three of
    /// text, which no look sets (owner, 2026-10-30).
    private var lines: some View {
        GeometryReader { window in
            let unit = window.size.height / 12
            VStack(alignment: .leading, spacing: unit * 0.7) {
                line(unit, share: 1).padding(.bottom, unit * 0.5)
                line(unit, share: 1)
                line(unit, share: 0.55)
                line(unit, share: 0.55)
            }
            .padding(unit * 1.4)
            .frame(width: window.size.width, alignment: .leading)
        }
    }

    private func line(_ unit: CGFloat, share: CGFloat) -> some View {
        Capsule()
            .fill(SettingsTheme.lookWindowLine)
            .frame(height: unit * 0.8)
            .scaleEffect(x: share, anchor: .leading)
    }
}

/// The App Bar's apps on a look's picture (#1740): Finder, Safari
/// and Mail in the Dock's order, each its own icon, or its App Font
/// ligature for a look drawing symbols.
extension LookPlate {
    static let apps: [(bundleID: String, ligature: String)] = [
        ("com.apple.finder", ":finder:"),
        ("com.apple.Safari", ":safari:"),
        ("com.apple.mail", ":mail:"),
    ]

    @MainActor static func appArt(
        _ source: BarAppIconSource
    ) -> [HomeCardBarsTile.BarArt] {
        apps.map { app in
            source == .appFont && AppFont.font(size: 12) != nil
                ? .appFont(app.ligature)
                : .icon(
                    AppIconCache.shared.fixedIcon(forBundleID: app.bundleID)
                )
        }
    }

}
