import AppKit
import KiwiDeskCore

/// One screen's picture in the Space overview (#4528). Never key: the
/// keys are `SpaceOverviewKeyPanel`'s, so a pick can hand them back
/// while the picture still stands. Never opaque, or web windows behind
/// it stop drawing.
class SpaceOverviewPanel: NSPanel {
    /// A key or a button went down here, at this uptime.
    var onInput: (TimeInterval) -> Void = { _ in }

    override var canBecomeKey: Bool { false }

    init(_ frame: CGRect) {
        super.init(
            contentRect: frame,
            styleMask: [
                .borderless, .fullSizeContentView, .nonactivatingPanel,
            ],
            backing: .buffered,
            defer: true
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = BarPanel.aboveLevel
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    override func sendEvent(_ event: NSEvent) {
        noteInput(event)
        super.sendEvent(event)
    }

    final func noteInput(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown, .rightMouseDown, .keyDown:
            onInput(event.timestamp)
        default: break
        }
    }
}

/// Holds the keyboard for the whole overview and shows the search
/// field, where the input methods' own windows then stand too. Fully
/// clear until something is typed, so a click goes through it.
final class SpaceOverviewKeyPanel: SpaceOverviewPanel {
    /// Whether the overview took the key.
    var onKey: (NSEvent) -> Bool = { _ in false }
    var onModifiers: (NSEvent.ModifierFlags) -> Void = { _ in }
    var onClose: () -> Void = {}
    /// An input method is composing: its keys are its own.
    var isComposing: () -> Bool = { false }

    override var canBecomeKey: Bool { true }

    override init(_ frame: CGRect) {
        super.init(frame)
        // A press raises a drawn panel within its own level.
        level = NSWindow.Level(rawValue: BarPanel.aboveLevel.rawValue + 1)
    }

    override func sendEvent(_ event: NSEvent) {
        noteInput(event)
        switch event.type {
        case .flagsChanged: onModifiers(event.modifierFlags)
        case .keyDown where !isComposing() && onKey(event): return
        default: break
        }
        super.sendEvent(event)
    }

    /// Its own ⌘ chords, then the File and Edit chords, any other
    /// chord a KiwiDesk menu holds swallowed (gui-windows.md, #2246).
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        noteInput(event)
        guard isKeyWindow, event.type == .keyDown,
            event.modifierFlags.contains(.command)
        else { return super.performKeyEquivalent(with: event) }
        // Swallowed while composing too, or ⌘Q would quit KiwiDesk.
        return (!isComposing() && onKey(event))
            || super.performKeyEquivalent(with: event)
            || MainMenu.performPanelChord(event)
            || MainMenu.holdsChord(event)
    }

    override func performClose(_ sender: Any?) { onClose() }

    override func validateUserInterfaceItem(
        _ item: any NSValidatedUserInterfaceItem
    ) -> Bool {
        item.action == #selector(NSWindow.performClose(_:))
            || super.validateUserInterfaceItem(item)
    }
}
