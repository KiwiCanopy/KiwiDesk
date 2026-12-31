import AppKit

/// The chip's words and symbols, side by side; the first text gives
/// way where they do not fit.
@MainActor
final class ShelfChipWords: NSView {
    private var face = ShelfChipView.Face([])
    private var shelf = KiwiShelf()
    private var gap: CGFloat = 0
    private var ink = NSColor.labelColor

    override var isFlipped: Bool { true }

    func show(
        _ face: ShelfChipView.Face,
        shelf: KiwiShelf,
        gap: CGFloat,
        ink: NSColor
    ) {
        self.face = face
        self.shelf = shelf
        self.gap = gap
        self.ink = ink
        needsDisplay = true
    }

    static func sizes(
        of face: ShelfChipView.Face,
        shelf: KiwiShelf
    ) -> [CGSize] {
        face.parts.map { part in
            switch part {
            case .text(let text):
                words(text, face, shelf, ink: .labelColor).size()
            case .symbol(let name):
                symbol(name, face, ink: .labelColor)?.size ?? .zero
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        var sizes = Self.sizes(of: face, shelf: shelf)
        let whole =
            sizes.reduce(0) { $0 + $1.width }
            + gap * CGFloat(max(sizes.count - 1, 0))
        let over = whole - bounds.width
        if over > 0,
            let first = face.parts.firstIndex(where: {
                if case .text = $0 { true } else { false }
            })
        {
            sizes[first].width = max(0, sizes[first].width - over)
        }
        var x: CGFloat = 0
        for (part, size) in zip(face.parts, sizes) {
            let rect = CGRect(
                x: x,
                y: (bounds.height - size.height) / 2,
                width: size.width,
                height: size.height
            )
            switch part {
            case .text(let text):
                Self.words(text, face, shelf, ink: ink).draw(
                    with: rect,
                    options: [
                        .usesLineFragmentOrigin, .truncatesLastVisibleLine,
                    ]
                )
            case .symbol(let name):
                Self.symbol(name, face, ink: ink)?.draw(
                    in: rect,
                    from: .zero,
                    operation: .sourceOver,
                    fraction: 1,
                    respectFlipped: true,
                    hints: nil
                )
            }
            x += size.width + gap
        }
    }

    private static func words(
        _ text: String,
        _ face: ShelfChipView.Face,
        _ shelf: KiwiShelf,
        ink: NSColor
    ) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        return NSAttributedString(
            string: text,
            attributes: [
                .font: shelf.textFont(
                    ofSize: face.textSize,
                    emphasis: face.isBold ? .semibold : .regular
                ),
                .foregroundColor: ink,
                .paragraphStyle: style,
            ]
        )
    }

    private static func symbol(
        _ name: String,
        _ face: ShelfChipView.Face,
        ink: NSColor
    ) -> NSImage? {
        SymbolImage.named(name)?.withSymbolConfiguration(
            NSImage.SymbolConfiguration(
                pointSize: face.textSize - 1,
                weight: face.isBold ? .semibold : .regular
            ).applying(.init(paletteColors: [ink]))
        )
    }
}
