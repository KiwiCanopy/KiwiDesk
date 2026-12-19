import AppKit
import KiwiDeskCore
import os

/// ⌘Q, ⌘H and ⌘W's machine half (#3951): Core's doors, the watch
/// that reads the list again as an app goes, and the keyboard, which
/// macOS hands the next app when the front one quits or hides.
extension JumpPanelController {
    func wireActs(_ model: JumpModel) {
        model.actDoors = JumpActDoors(
            refusal: { [weak self] in
                self?.core.jumpActRefusal($0, on: $1)
            },
            run: { [weak self, weak model] act, target, refused in
                guard let self, let model else { return }
                switch act {
                case .quit: core.jumpQuit(target)
                case .hide: core.jumpHide(target)
                case .close: core.jumpClose(target, refused: refused)
                }
                watchActs(model)
            },
            landed: { [weak self] in
                self?.core.jumpActLanded($0, on: $1) ?? true
            },
            loadList: { [weak self] in
                guard let self else { return nil }
                let snapshot = core.jumpSnapshot(on: hubArea)
                return (snapshot, Self.appCandidates(snapshot))
            }
        )
    }

    /// Looks every tenth of a second while an app has yet to answer,
    /// then every second while one is still there.
    private func watchActs(_ model: JumpModel) {
        endActWatch()
        actWatch = Task { [weak self, weak model] in
            while !Task.isCancelled {
                guard let model, self?.isOpen == true, !model.acts.isIdle
                else { return }
                let waiting =
                    !model.acts.pending.isEmpty || model.acts.owesRead
                try? await Task.sleep(for: .milliseconds(waiting ? 100 : 1000))
                guard !Task.isCancelled else { return }
                model.settleActs()
            }
        }
    }

    func endActWatch() {
        actWatch?.cancel()
        actWatch = nil
    }

    /// Whether a lost keyboard is the act's doing, and taken back:
    /// the next app coming forward as the front one goes (measured
    /// within 30 ms, macOS 27.3). A click elsewhere still closes, a
    /// trackpad tap too, whose button is up again by now.
    func takesKeysBack() -> Bool {
        guard isOpen, let panel, let model = currentModel,
            NSEvent.pressedMouseButtons == 0, !Self.clickedJustNow,
            model.acts.takesKeys(
                at: DesktopsLanding.uptime(),
                ended: {
                    core.jumpActRefusal(.quit, on: $0.target) == .notOpen
                }
            )
        else { return false }
        jumpLog.log("KiwiDesk: jump takes the keys back")
        handBack.present(panel) { [weak self] in self?.isOpen == true }
        return true
    }

    private static var clickedJustNow: Bool {
        [CGEventType.leftMouseDown, .rightMouseDown].contains {
            CGEventSource.secondsSinceLastEventType(
                .combinedSessionState,
                eventType: $0
            ) < 0.3
        }
    }
}
