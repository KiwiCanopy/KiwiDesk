import KiwiDeskCore

/// A gesture's one short word on its row (#4152 ▸ lane 5): no finger
/// count, which the symbol's dots carry; `input` stays the full name.
extension GestureListWords {
    static func short(_ input: GestureInput) -> String {
        switch input {
        case .drag: L("shortcuts.gestures.short.drag", "Drag")
        case .hoverMove: L("shortcuts.gestures.short.move", "Move")
        case .click: L("shortcuts.gestures.short.click", "Click")
        case .rightClick:
            L("shortcuts.gestures.short.right_click", "Right-click")
        case .wheelClick:
            L("shortcuts.gestures.short.wheel_click", "Wheel click")
        case .sideButtons:
            L("shortcuts.gestures.short.side_buttons", "Side buttons")
        case .wheel: L("shortcuts.gestures.short.scroll", "Scroll")
        case .wheelX: L("shortcuts.gestures.short.sideways", "Sideways")
        case .tap2, .tap3, .tap4, .tap5:
            L("shortcuts.gestures.short.tap", "Tap")
        case .swipe2, .swipe3, .swipe4, .swipe5:
            L("shortcuts.gestures.short.swipe", "Swipe")
        case .spread, .spread4:
            L("shortcuts.gestures.short.spread", "Spread")
        case .pinchTogether, .pinchTogether4:
            L("shortcuts.gestures.short.pinch", "Pinch")
        case .rotate: L("shortcuts.gestures.short.rotate", "Rotate")
        case .forceClick: self.input(input)
        }
    }
}
