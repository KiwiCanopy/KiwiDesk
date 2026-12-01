import KiwiDeskCore
import SwiftUI

/// A look's card in the picker (#3719, amending #3038 ▸ Ruling
/// 2026-11-23): the focused Space's own windows where the look
/// would place them, the look's rings and its bars at its own
/// edges with the focused Space marked, over the look's ground.
/// `desk` is Core's snapshot taken when the picker opened; nil or
/// empty draws the ground and bars only. `scale` is the card's
/// size against the screen it shows. Decorative to VoiceOver: the
/// card's element speaks for it.
struct LookCardScene: View {
    let settings: TilingSettings
    let spaceLabels: [SpaceGlyph]
    /// The focused Space's place among `spaceLabels`.
    let activeSpace: Int
    let desk: LookCardDesk?
    let scale: CGFloat
    /// The card's size; its height is also the ground's haze reach.
    let size: CGSize

    var body: some View {
        ZStack {
            LookGround(settings: settings, reach: size.height * 0.9)
            HomeCardBarsTile(
                settings: settings,
                pocketStands: false,
                spaceCount: spaceLabels.count,
                scale: scale * Self.barScale,
                spaceLabels: spaceLabels,
                activeSpace: activeSpace,
                appArt: nil,
                drawsChrome: false,
                aspect: size.width / max(size.height, 1)
            )
            .environment(
                \.schematicPalette,
                HomeCardPlate.darkPalette(settings)
            )
            if let desk {
                LookCardWindows(
                    settings: settings,
                    desk: desk,
                    scale: scale,
                    size: size
                )
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .accessibilityHidden(true)
    }

    /// Schematic points per card point: the bars tile draws a live
    /// point at half a schematic one (`indicatorPerPoint`).
    static let barScale: CGFloat = 2
}

/// The desk's windows, back to front, each at its frame mapped from
/// the screen below the menu bar onto the card. The focused one
/// wears the look's ring, the rest its unfocused ring where on.
struct LookCardWindows: View {
    let settings: TilingSettings
    let desk: LookCardDesk
    let scale: CGFloat
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(desk.windows, id: \.id) { window in
                let rect = mapped(window.frame)
                LookCardWindow(
                    settings: settings,
                    name: window.appName,
                    icon: window.bundleID.map {
                        AppIconCache.shared.icon(forBundleID: $0)
                    },
                    focused: window.focused,
                    scale: scale
                )
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
            }
        }
        .frame(
            width: size.width,
            height: size.height,
            alignment: .topLeading
        )
    }

    /// `frame`, in AX points, on the card, at one scale for both
    /// axes so a card of another shape never stretches a window.
    func mapped(_ frame: CGRect) -> CGRect {
        let screen = desk.screen
        let s = size.width / max(screen.width, 1)
        return CGRect(
            x: (frame.minX - screen.minX) * s,
            y: (frame.minY - screen.minY) * s,
            width: max(frame.width * s, 0),
            height: max(frame.height * s, 0)
        )
    }
}

/// One window: a title strip with its app's icon and name over light
/// paper,
/// and the ring outside its edge, reaching into the gap as the
/// desk's ring does.
struct LookCardWindow: View {
    let settings: TilingSettings
    let name: String
    /// The app's icon, nil where none is known: the strip then shows
    /// the name alone (#3769).
    var icon: NSImage?
    let focused: Bool
    let scale: CGFloat

    var body: some View {
        let border = settings.borderStyle
        let ring = ringWidth
        GeometryReader { box in
            VStack(spacing: 0) {
                titleStrip(width: box.size.width)
                LookCardBody(scale: scale)
            }
            .clipShape(windowShape)
        }
        .overlay {
            Group {
                if focused, border.enabled {
                    ringShape.strokeBorder(
                        SheenPaint.style(
                            border.focusedColor,
                            sheen: border.sheen
                        ),
                        lineWidth: ring
                    )
                } else if !focused, border.unfocusedEnabled {
                    ringShape.strokeBorder(
                        Color(kiwiHex: border.unfocusedColor),
                        lineWidth: ring
                    )
                }
            }
            .padding(-ring)
        }
    }

    /// The window keeps macOS's rounded corners; a square look
    /// squares only its ring (#3038 ▸ Ruling, Corners).
    private var windowShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Self.windowRadius * scale)
    }

    /// The ring's outer edge, round with the window's corner grown
    /// by the ring's width.
    private var ringShape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: settings.borderStyle.cornerStyle == .square
                ? 0 : Self.windowRadius * scale + ringWidth
        )
    }

    private var ringWidth: CGFloat {
        max(1, settings.borderStyle.clampedWidth * scale)
    }

    /// The app's name on one line, cut at its end, and no name
    /// where too few letters would show.
    private func titleStrip(width: CGFloat) -> some View {
        let size = Self.titleSize(scale)
        let shows = Self.titleShows(width: width, size: size, icon: icon)
        return ZStack {
            SettingsTheme.lookWindowLine
            // Icon and name centred as one group, as a macOS title
            // with its proxy icon (#3769).
            HStack(spacing: size * Self.iconGap) {
                if shows.icon, let icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(
                            width: size * Self.iconSide,
                            height: size * Self.iconSide
                        )
                }
                if shows.name {
                    Text(name)
                        .font(.system(size: size, weight: .medium))
                        .foregroundStyle(SettingsTheme.lookGround)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .padding(.horizontal, size * 0.5)
        }
        .frame(height: max(Self.titleBar * scale, size * 1.6))
    }

    /// What a strip `width` wide shows at title size `size`: icon
    /// and name, then the icon alone, then nothing; with no icon
    /// the name alone from `lettersShown` sizes (#3769).
    static func titleShows(
        width: CGFloat,
        size: CGFloat,
        icon: NSImage?
    ) -> (icon: Bool, name: Bool) {
        guard icon != nil else {
            return (false, width >= size * lettersShown)
        }
        let both = iconSide + iconGap + lettersShown + 1
        if width >= size * both { return (true, true) }
        return (width >= size * (iconSide + 1), false)
    }

    /// Readable at the card's size, 10 pt at least and never larger
    /// than a real title.
    static func titleSize(_ scale: CGFloat) -> CGFloat {
        min(13, max(10, 13 * scale * 1.4))
    }

    /// A strip narrower than this many title sizes shows no name.
    static let lettersShown: CGFloat = 3
    /// The icon's side and its gap to the name, in title sizes: the
    /// title's line height, as a 16 pt proxy icon by a 13 pt title.
    static let iconSide: CGFloat = 1.25
    static let iconGap: CGFloat = 0.35
    /// macOS's title bar, in screen points.
    static let titleBar: CGFloat = 28
    static let windowRadius: CGFloat = 10
}

/// A window's body: light paper with placeholder lines, no words
/// to translate.
private struct LookCardBody: View {
    let scale: CGFloat

    var body: some View {
        GeometryReader { box in
            let unit = max(3, 9 * scale)
            VStack(alignment: .leading, spacing: unit * 0.8) {
                ForEach(Array(Self.shares.enumerated()), id: \.offset) {
                    line(unit, share: $0.element)
                }
            }
            .padding(unit * 1.4)
            .frame(
                width: box.size.width,
                height: box.size.height,
                alignment: .topLeading
            )
            .clipped()
        }
        .background(SettingsTheme.lookWindow)
    }

    private func line(_ unit: CGFloat, share: CGFloat) -> some View {
        Capsule()
            .fill(SettingsTheme.lookWindowLine)
            .frame(height: unit * 0.7)
            .scaleEffect(x: share, anchor: .leading)
    }

    private static let shares: [CGFloat] = [0.7, 1, 0.55, 0.8, 0.4]
}
