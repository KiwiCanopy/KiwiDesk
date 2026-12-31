import AppKit
import KiwiDeskCore
import SwiftUI

/// The search field over the Spaces (#4528): there from the start to
/// take the typing, seen once there is text.
@MainActor
final class SpaceOverviewField: NSView, NSTextFieldDelegate {
    var onText: (String) -> Void = { _ in }
    /// The drawn screens: VoiceOver starts in the key panel, which has
    /// the field alone.
    var screens: [SpaceOverviewView] = []
    private let plate = NSView()
    private let glass = NSImageView()
    let field = NSTextField()
    private let count = NSTextField(labelWithString: "")
    private let none = NSTextField(labelWithString: "")
    static let height: CGFloat = 40

    override var isFlipped: Bool { true }

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        plate.wantsLayer = true
        plate.layer?.cornerRadius = Self.height / 2
        plate.layer?.borderWidth = 1
        glass.image = NSImage(
            systemSymbolName: "magnifyingglass",
            accessibilityDescription: nil
        )
        glass.contentTintColor = NSColor(SettingsTheme.ink2)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 17)
        field.textColor = NSColor(SettingsTheme.ink)
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        field.setAccessibilityLabel(SpaceOverviewText.search)
        for label in [count, none] {
            label.font = .systemFont(ofSize: 13)
            label.textColor = NSColor(SettingsTheme.ink2)
        }
        for view in [plate, glass, field, count, none] { addSubview(view) }
        alphaValue = 0
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show(_ model: SpaceOverviewModel) {
        if field.stringValue != model.query, !isComposing {
            field.stringValue = model.query
        }
        alphaValue = field.stringValue.isEmpty ? 0 : 1
        if let match = model.matchCount {
            let words = SpaceOverviewText.count(match.number, of: match.of)
            count.stringValue = words + "  ↑ ↓"
        } else {
            count.stringValue = ""
        }
        none.stringValue =
            !model.query.isEmpty && model.matches.isEmpty
            ? SpaceOverviewText.noMatch : ""
        needsLayout = true
    }

    override func accessibilityChildren() -> [Any]? { [field] + screens }

    var isComposing: Bool {
        (field.currentEditor() as? NSTextView)?.hasMarkedText() ?? false
    }

    override func layout() {
        super.layout()
        plate.frame = bounds
        effectiveAppearance.performAsCurrentDrawingAppearance {
            plate.layer?.backgroundColor = NSColor(SettingsTheme.card).cgColor
            plate.layer?.borderColor = NSColor(SettingsTheme.hairline).cgColor
        }
        let side = count.stringValue.isEmpty ? none : count
        side.sizeToFit()
        (side === count ? none : count).frame = .zero
        let middle = bounds.height / 2
        glass.frame = CGRect(x: 14, y: middle - 9, width: 18, height: 18)
        side.frame.origin = CGPoint(
            x: bounds.width - side.frame.width - 16,
            y: middle - side.frame.height / 2
        )
        let tall = field.intrinsicContentSize.height
        field.frame = CGRect(
            x: 38,
            y: middle - tall / 2,
            width: max(0, side.frame.minX - 12 - 38),
            height: tall
        )
    }

    func controlTextDidChange(_ notification: Notification) {
        onText(field.stringValue)
    }
}
