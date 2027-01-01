import AppKit
import KiwiDeskCore

/// What stands for a window's picture in the Space overview (#4528):
/// its app's icon, with its title on a panel. The text keeps one size
/// whatever the panel's, so it stays readable, and gives way in steps.
@MainActor
final class SpaceOverviewStandIn {
    struct Content {
        var icon: NSImage?
        /// Nil draws the icon alone.
        var title: String?
        var ink: CGColor
        var room: SpaceOverviewRoom
        /// Pixels per point.
        var scale: CGFloat
    }

    /// Where the two go in the room they have.
    struct Form: Equatable {
        /// The most lines the title takes, 0 for none.
        var lines = 0
        /// Side by side in place of one over the other.
        var isRow = false
        /// Zero where not even the icon fits.
        var icon: CGFloat = 0
        /// The most the title takes across.
        var width: CGFloat = 0

        init(_ free: CGSize, hasTitle: Bool) {
            let shorter = min(free.width, free.height)
            if hasTitle, free.width >= 100, (16..<60).contains(free.height) {
                isRow = true
                lines = 1
                icon = 14
                width = free.width - 8 - 14 - 6 - 8
                return
            }
            guard shorter >= 20 else { return }
            icon = min(64, max(16, shorter * 0.4))
            guard hasTitle, free.width >= 96, free.height >= 60 else {
                return
            }
            lines = free.height >= 88 ? 2 : 1
            width = min(free.width - 24, 240)
        }

        /// What both take, in whole points; `words` is the title's.
        func block(_ words: CGSize?) -> CGSize {
            guard let words else {
                return CGSize(width: ceil(icon), height: ceil(icon))
            }
            return isRow
                ? CGSize(
                    width: icon + 6 + words.width,
                    height: max(icon, words.height)
                )
                : CGSize(
                    width: ceil(max(icon, words.width)),
                    height: ceil(icon + 8 + words.height)
                )
        }
    }

    /// One drawn title; drawn again only for another.
    private struct Line: Equatable {
        let title: String
        let lines: Int
        let isRow: Bool
        let width: CGFloat
        let ink: CGColor
        let scale: CGFloat
    }

    /// Kept while the room and the title stay.
    private struct Spot {
        let room: SpaceOverviewRoom
        let title: String?
        var form: Form
        /// Of the two together, on the panel at rest.
        var origin: CGPoint
    }

    let box = CALayer()
    private let icon = CALayer()
    private let text = CALayer()
    private var line: Line?
    private var spot: Spot?
    /// What the icon and the title take of the panel at rest.
    private(set) var block = CGRect.null
    /// The icon and the title, each at its place on the panel at rest.
    var parts: [CGRect] {
        [icon, text].filter { !$0.isHidden }.map(\.frame)
    }

    init() {
        icon.contentsGravity = .resizeAspect
        for layer in [icon, text] { box.addSublayer(layer) }
    }

    /// Draws into a panel of `size`: as at rest, moved with it, or
    /// scaled with it as a whole in the hand.
    func draw(_ content: Content, on size: CGSize, isLifted: Bool) {
        let room = content.room
        place(content)
        box.setAffineTransform(.identity)
        box.bounds = CGRect(origin: .zero, size: room.size)
        let share = room.size.width > 0 ? size.width / room.size.width : 1
        if isLifted {
            box.position = CGPoint(x: size.width / 2, y: size.height / 2)
            box.setAffineTransform(CGAffineTransform(scaleX: share, y: share))
        } else {
            let down =
                room.size.height > 0 ? size.height / room.size.height : 1
            let held = block.isNull ? box.bounds : block
            box.position = CGPoint(
                x: room.size.width / 2 + held.midX * (share - 1),
                y: room.size.height / 2 + held.midY * (down - 1)
            )
        }
    }

    /// The form and place for `content`: as large as the whole panel
    /// gives wherever that fits, else what its largest free part takes.
    private func spot(_ content: Content) -> Spot {
        let room = content.room
        if let spot, spot.room == room, spot.title == content.title {
            return spot
        }
        let hasTitle = content.title != nil
        let whole = Form(room.size, hasTitle: hasTitle)
        let part = Form(room.free.size, hasTitle: hasTitle)
        var found = Spot(
            room: room,
            title: content.title,
            form: part,
            origin: room.free.origin
        )
        for (form, margin) in [(whole, 6.0), (part, 6), (part, 0)]
        where form.icon > 0 {
            let title = form.lines > 0 ? content.title : nil
            let words = title.map {
                Self.size(of: Self.words($0, form, content.ink), form)
            }
            let size = form.block(words)
            guard let origin = room.origin(of: size, margin: margin) else {
                continue
            }
            found.form = form
            found.origin = origin
            break
        }
        spot = found
        return found
    }

    private func place(_ content: Content) {
        let spot = spot(content)
        let form = spot.form
        let title = form.lines > 0 ? content.title : nil
        icon.isHidden = form.icon == 0
        icon.contents = content.icon
        text.isHidden = title == nil
        let words = title.map { show($0, form, content) }
        let whole = CGRect(origin: spot.origin, size: form.block(words))
        block = icon.isHidden ? .null : whole
        let side = form.icon
        let took = words ?? .zero
        icon.frame = CGRect(
            x: form.isRow
                ? whole.minX : (whole.midX - side / 2).rounded(.down),
            y: form.isRow
                ? (whole.midY - side / 2).rounded(.down) : whole.minY,
            width: side,
            height: side
        )
        text.frame = CGRect(
            origin: CGPoint(
                x: form.isRow
                    ? whole.maxX - took.width
                    : (whole.midX - took.width / 2).rounded(.down),
                y: form.isRow
                    ? (whole.midY - took.height / 2).rounded(.down)
                    : whole.maxY - took.height
            ),
            size: took
        )
    }

    /// The size the title takes, its tail cut.
    private func show(
        _ title: String,
        _ form: Form,
        _ content: Content
    ) -> CGSize {
        let next = Line(
            title: title,
            lines: form.lines,
            isRow: form.isRow,
            width: form.width,
            ink: content.ink,
            scale: content.scale
        )
        guard next != line else { return text.bounds.size }
        line = next
        let words = Self.words(title, form, content.ink)
        let size = Self.size(of: words, form)
        let image = NSImage(size: size, flipped: true) { rect in
            words.draw(
                with: rect,
                options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
            )
            return true
        }
        text.contentsScale = content.scale
        text.contents = image.layerContents(forContentsScale: content.scale)
        text.bounds.size = size
        return size
    }

    static func lineHeight(_ form: Form) -> CGFloat { form.isRow ? 14 : 16 }

    static func size(of words: NSAttributedString, _ form: Form) -> CGSize {
        let most = CGSize(
            width: form.width,
            height: lineHeight(form) * CGFloat(form.lines)
        )
        let wanted = words.boundingRect(
            with: most,
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
        )
        return CGSize(
            width: min(most.width, ceil(wanted.width)),
            height: min(most.height, ceil(wanted.height))
        )
    }

    static func words(
        _ title: String,
        _ form: Form,
        _ ink: CGColor
    ) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = form.isRow ? .natural : .center
        style.minimumLineHeight = lineHeight(form)
        style.maximumLineHeight = lineHeight(form)
        // A document's name has no spaces to wrap at.
        style.lineBreakMode =
            form.lines > 1 ? .byWordWrapping : .byTruncatingTail
        return NSAttributedString(
            string: title.replacing(/\s+/, with: " "),
            attributes: [
                .font: NSFont.systemFont(
                    ofSize: form.isRow ? 11 : 13,
                    weight: .medium
                ),
                .foregroundColor: NSColor(cgColor: ink) ?? .labelColor,
                .paragraphStyle: style,
            ]
        )
    }
}
