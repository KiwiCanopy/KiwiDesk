import Foundation

/// A focused-window verb that may name its window instead (#1518,
/// the owner's 2026-09-29 ruling): the optional `.window` argument,
/// an id `get_state` reports. Where it sits is read off the verb's
/// record, so the decoder and the #292 preflight ask the one copy
/// the catalogue states — and a handler whose record takes one
/// reads it only through `commandTarget`, the Desktop moves through
/// `awayTarget` and the minimize verbs through `minimizedTarget` ahead
/// of it (`WindowArgumentReachTests`).
extension APIReference {
    /// The position of `command`'s window argument, nil for a verb
    /// that takes none.
    static func windowArgumentIndex(_ command: String) -> Int? {
        entry(named: command)?.record.arguments.firstIndex {
            $0.kind == .window
        }
    }
}

/// What a window-explicit verb acts on.
enum CommandTarget {
    case window(WindowID)
    case refused(CommandResponse)
}

extension KiwiCore {
    /// Whether a call acts on the implicit focused window: a
    /// focused verb naming no window. The #292 preflight asks
    /// this.
    func impliesFocus(_ command: String, _ args: [JSONValue]) -> Bool {
        FocusedCommandPolicy.isFocused(command)
            && !namesWindow(command, args)
    }

    /// Whether `args` name the window `command` acts on.
    func namesWindow(_ command: String, _ args: [JSONValue]) -> Bool {
        guard let index = APIReference.windowArgumentIndex(command),
            args.indices.contains(index)
        else { return false }
        return args[index] != .null
    }

    /// The window `command` acts on: the one `args` name, else the
    /// focused one. A verb whose record takes no window refuses
    /// rather than guess — only a window-capable handler calls
    /// this, so a miss is drift.
    func commandTarget(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandTarget {
        guard let index = APIReference.windowArgumentIndex(command)
        else {
            return .refused(.fail("\(command) takes no window argument"))
        }
        guard args.indices.contains(index), args[index] != .null else {
            guard let focused = focusedWindowID else {
                return .refused(.fail("no focused window"))
            }
            return .window(focused)
        }
        return windowTarget(args[index])
    }

    /// The away window `args` name, for the one verb family that
    /// reaches one (#3034); nil leaves the call to `commandTarget`,
    /// which refuses an id it does not track.
    func awayTarget(_ command: String, _ args: [JSONValue]) -> AwayWindow? {
        guard let index = APIReference.windowArgumentIndex(command),
            args.indices.contains(index),
            let id = windowID(args[index]),
            state.windows[id] == nil
        else { return nil }
        return state.awayWindows[id]
    }

    /// The minimized window `args` name, for the verbs that reach one
    /// (#4528); nil leaves the call to `commandTarget`.
    func minimizedTarget(
        _ command: String,
        _ args: [JSONValue]
    ) -> StateCoordinator.MinimizedWindow? {
        guard let index = APIReference.windowArgumentIndex(command),
            args.indices.contains(index),
            let id = windowID(args[index]),
            state.windows[id] == nil
        else { return nil }
        return minimizedRecord(id)
    }

    /// The one parse of a window id: `exactly:` refuses a fraction,
    /// a negative and the out-of-range alike.
    private func windowID(_ value: JSONValue) -> WindowID? {
        value.numberValue
            .flatMap { UInt32(exactly: $0) }
            .map(WindowID.init)
    }

    /// The tracked window `value` names. Outside `commandTarget` only
    /// for an id that sits where the record's `.window` argument
    /// cannot: the first of `swap`'s two and `swap_here`'s (#2509).
    func windowTarget(_ value: JSONValue) -> CommandTarget {
        guard let spelled = value.stringValue else {
            return .refused(.fail("expected window id"))
        }
        guard let id = windowID(value) else {
            return .refused(.fail("unknown window: \(spelled)"))
        }
        let raw = id.raw
        guard state.windows[id] != nil else {
            guard let away = state.awayWindows[id] else {
                return .refused(.fail("unknown window: \(spelled)"))
            }
            // It exists, out of the command's reach (#3034).
            let fullScreen = awayIsFullScreen(
                away,
                in: desktopMemory.readDesktops()
            )
            return .refused(
                .fail(
                    "this command cannot reach "
                        + (fullScreen
                            ? "full-screen window \(raw)"
                            : "window \(raw) on another Desktop")
                )
            )
        }
        return .window(id)
    }
}
