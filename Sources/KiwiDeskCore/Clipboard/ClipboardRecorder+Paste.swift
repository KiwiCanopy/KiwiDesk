import Foundation

/// The app a paste goes to: the one in front as KiwiHub opened.
public struct ClipboardPasteTarget: Equatable, Sendable {
    let pid: pid_t
}

/// An item KiwiDesk put on the pasteboard, for `paste` to know it is
/// still the one there.
public struct ClipboardWrite: Equatable, Sendable {
    let count: Int
}

public enum ClipboardPickOutcome: Equatable, Sendable {
    /// On the pasteboard, and nothing pressed yet.
    case written(ClipboardWrite)
    /// The item, or what it held, is no longer in the history.
    case gone
    /// The history is not open; the item may well still be in it.
    case notOpen
    case failed
}

public enum ClipboardPasteOutcome: Equatable, Sendable {
    /// ⌘V was pressed. Whether the app took it nobody says.
    case pressed
    /// Nothing was pressed; the item is on the pasteboard, except
    /// after `clipboardChanged`.
    case copied(Reason)

    public enum Reason: Equatable, Sendable {
        case noAccessibility
        /// Another app is in front, or none was as KiwiHub opened.
        case appChanged
        /// A window of KiwiDesk's would have taken the ⌘V.
        case ownWindow
        /// Something newer was copied meanwhile.
        case clipboardChanged
        case notPressed
    }
}

extension ClipboardRecorder {
    /// Puts an item on the pasteboard, as text alone where `plain`.
    /// It changes nothing in the history: the write is noted, so the
    /// next tick passes over it.
    func pick(_ id: UUID, plain: Bool = false) async -> ClipboardPickOutcome {
        let stored: ClipboardCopy.Content?
        do {
            stored = try await store.content(of: id)
        } catch {
            return error is ClipboardStore.NotOpen ? .notOpen : .failed
        }
        guard var content = stored else { return .gone }
        if plain, case .text(let text, _) = content { content = .text(text) }
        let (count, wrote) = machine.pasteboard.write(content)
        watch.noteOwnWrite(count)
        return wrote ? .written(ClipboardWrite(count: count)) : .failed
    }

    /// Presses ⌘V for `written` in `target`. Call it once KiwiHub is
    /// off the screen: the wait starts here, and every condition is
    /// asked after it, since a ⌘V that lands elsewhere pastes into
    /// the wrong window. A password field is no obstacle.
    func paste(
        _ written: ClipboardWrite,
        into target: ClipboardPasteTarget?
    ) async -> ClipboardPasteOutcome {
        await machine.handOver()
        guard machine.canPressKeys() else { return .copied(.noAccessibility) }
        guard !machine.ownWindowHasKeys() else { return .copied(.ownWindow) }
        guard let target, machine.frontPID() == target.pid
        else { return .copied(.appChanged) }
        guard machine.pasteboard.changeCount == written.count
        else { return .copied(.clipboardChanged) }
        return machine.pressPaste() ? .pressed : .copied(.notPressed)
    }
}
