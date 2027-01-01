import KiwiDeskCore

/// What ⌘Q, ⌘H, ⌘W and ⌘M ask of Core; a test's acts on nothing.
@MainActor
struct JumpActDoors {
    /// Whether the target is still what the panel read, asked first.
    var stands: (JumpAct, JumpActTarget) -> Bool = { _, _ in true }
    /// Core's refusal, asked at the press.
    var refusal: (JumpAct, JumpActTarget) -> JumpActBlock? = { _, _ in nil }
    /// Runs the act; the closure hears a window without the button.
    var run:
        (
            JumpAct, JumpActTarget,
            @escaping @MainActor (JumpActBlock) -> Void
        ) -> Void = { _, _, _ in }
    var landed: (JumpAct, JumpActTarget) -> Bool = { _, _ in true }

    /// The one wiring, KiwiHub's and the overview's; `ran` follows
    /// every act.
    static func core(
        _ core: KiwiCore,
        ran: @escaping @MainActor () -> Void
    ) -> JumpActDoors {
        JumpActDoors(
            stands: { [weak core] in core?.jumpActStands($0, on: $1) ?? true },
            refusal: { [weak core] in core?.jumpActRefusal($0, on: $1) },
            run: { [weak core] act, target, refused in
                switch act {
                case .quit: core?.jumpQuit(target)
                case .hide: core?.jumpHide(target)
                case .close:
                    core?.jumpClose(target) { refused(.noCloseButton) }
                case .minimize:
                    core?.jumpMinimize(target) {
                        refused(.noMinimizeButton)
                    }
                }
                ran()
            },
            landed: { [weak core] in
                core?.jumpActLanded($0, on: $1) ?? true
            }
        )
    }
}

extension JumpActTarget {
    /// The acts that would undo themselves: ⌘H on a hidden app, ⌘M on
    /// a minimized window.
    var reversed: Set<JumpAct> {
        if isHiddenApp { return [.hide] }
        return isMinimized ? [.minimize] : []
    }
}
