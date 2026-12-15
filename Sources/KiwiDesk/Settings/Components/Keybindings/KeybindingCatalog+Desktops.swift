import KiwiDeskCore

/// macOS Desktop keybinding catalog rows (#884).
///
/// Uses bare integer arguments for Lua bindings (`desktopArg`, #4).
extension KeybindingCatalog {
    /// "Go to Desktop …" command rows (#26).
    static func goToDesktop(
        _ desktops: [Int],
        absent: Set<Int> = [],
        landings: [Int: ScreenLabel] = [:]
    ) -> [NavCommand] {
        desktops.map { number in
            NavCommand(
                label: "Go to Desktop \(number)",
                lua: "KiwiDesk.focus_desktop"
                    + "(\(desktopArg(number)))",
                icon: desktopIcon,
                displayLabel: {
                    L(
                        "keybinding.focus_desktop",
                        "Go to Desktop %1$@",
                        String(number)
                    )
                },
                unavailable: awayMark(number, in: absent),
                detail: landing(number, in: landings, absent: absent)
            )
        }
    }

    /// Interleaved "Move to Desktop" and "Move & follow" rows (#4, #25).
    static func moveToDesktop(
        _ desktops: [Int],
        absent: Set<Int> = [],
        landings: [Int: ScreenLabel] = [:]
    ) -> [NavCommand] {
        zip(
            moveToDesktopRows(
                desktops,
                absent: absent,
                landings: landings
            ),
            moveToDesktopFollowRows(
                desktops,
                absent: absent,
                landings: landings
            )
        )
        .flatMap { [$0, $1] }
    }

    /// "Move to Desktop …" command rows (#25).
    static func moveToDesktopRows(
        _ desktops: [Int],
        absent: Set<Int> = [],
        landings: [Int: ScreenLabel] = [:]
    ) -> [NavCommand] {
        desktops.map { number in
            NavCommand(
                label: "Move to Desktop \(number)",
                lua: "KiwiDesk.move_to_desktop"
                    + "(\(desktopArg(number)))",
                icon: desktopIcon,
                displayLabel: {
                    L(
                        "keybinding.move_to_desktop",
                        "Move to Desktop %1$@",
                        String(number)
                    )
                },
                unavailable: awayMark(number, in: absent),
                detail: landing(number, in: landings, absent: absent)
            )
        }
    }

    /// "Move to Desktop … & follow" command rows.
    static func moveToDesktopFollowRows(
        _ desktops: [Int],
        absent: Set<Int> = [],
        landings: [Int: ScreenLabel] = [:]
    ) -> [NavCommand] {
        desktops.map { number in
            NavCommand(
                label: "Move to Desktop \(number) & follow",
                lua: "KiwiDesk."
                    + "move_to_desktop_and_follow"
                    + "(\(desktopArg(number)))",
                icon: desktopIcon,
                displayLabel: {
                    L(
                        "keybinding.move_to_desktop_follow",
                        "Move to Desktop %1$@ & follow",
                        String(number)
                    )
                },
                unavailable: awayMark(number, in: absent),
                detail: landing(number, in: landings, absent: absent)
            )
        }
    }

    /// Accessibility hint for disconnected desktop row.
    private static func awayMark(
        _ number: Int,
        in absent: Set<Int>
    ) -> (@MainActor () -> String)? {
        guard absent.contains(number) else { return nil }
        return {
            L(
                "keybinding.desktop_away.axhint",
                "Not connected right now."
            )
        }
    }

    /// The screen a row's Desktop number lands on now (#2792), or
    /// that no Desktop has the number. Nil on one screen, which
    /// needs no screen named; the number is the row's title's
    /// (#3103).
    private static func landing(
        _ number: Int,
        in landings: [Int: ScreenLabel],
        absent: Set<Int>
    ) -> (@MainActor () -> String)? {
        if let screen = landings[number] {
            return { screen.displayName }
        }
        guard !landings.isEmpty, absent.contains(number) else {
            return nil
        }
        return {
            L("keybinding.desktop_absent", "Not present right now")
        }
    }

    /// The caption over Desktop rows whose Desktop is away, in
    /// Settings and the Shortcuts sheet alike.
    @MainActor static var desktopAwayCaption: String {
        L(
            "shortcuts.desktop_away",
            "Dimmed rows target a Desktop that isn't on any "
                + "screen right now. Their shortcuts stay "
                + "recorded and work again when it comes back."
        )
    }

    /// Desktops offered in keybinding UI and disconnected status (#92).
    struct DesktopOffer: Equatable {
        var desktops: [Int] = []
        var absent: Set<Int> = []
        /// Where each number lands now, with more than one screen.
        var landings: [Int: ScreenLabel] = [:]
        /// The numbers a move is bound to, where KiwiDesk switches
        /// Desktops but moves no window between them (#3931); nil
        /// where it does both.
        var boundMoves: Set<Int>?

        /// What the move rows draw: every Desktop, else the bound
        /// moves alone, dimmed.
        var forMoves: DesktopOffer {
            guard let boundMoves else { return self }
            return DesktopOffer(
                desktops: boundMoves.sorted(),
                absent: boundMoves
            )
        }

        static let none = DesktopOffer()
    }

    /// Whether a binding RECORDS a Desktop verb (#1125), the one
    /// answer every Desktop reader asks. An empty combo is a row
    /// nobody finished: clearing a row deletes it, so a blank one
    /// never came from the recorder.
    static func recordsDesktop(_ binding: KeyBinding) -> Bool {
        !binding.combo.isEmpty
            && desktopNumber(from: binding.lua) != nil
    }

    /// Whether a binding records a MOVE to a Desktop, with or
    /// without following it: one of the rows the macOS Desktops
    /// drawer draws (#2655).
    static func recordsDesktopMove(_ binding: KeyBinding) -> Bool {
        guard recordsDesktop(binding),
            let number = desktopNumber(from: binding.lua)
        else { return false }
        return moveToDesktop([number]).contains {
            $0.lua == binding.lua
        }
    }

    /// Builds desktop offer from live topology and bound shortcuts (#92).
    static func desktopOffer(
        live: [Int],
        bindings: [KeyBinding],
        landings: [Int: ScreenLabel] = [:],
        movable: Bool = true
    ) -> DesktopOffer {
        let bound = Set(
            bindings.filter(recordsDesktop)
                .compactMap { desktopNumber(from: $0.lua) }
        )
        let liveSet = Set(live)
        return DesktopOffer(
            desktops: liveSet.union(bound).sorted(),
            absent: bound.subtracting(liveSet),
            landings: landings,
            boundMoves: movable
                ? nil
                : Set(
                    bindings.filter(recordsDesktopMove)
                        .compactMap { desktopNumber(from: $0.lua) }
                )
        )
    }

    /// Resolves desktop command matching Lua body.
    static func desktopCommand(from lua: String) -> NavCommand? {
        guard let number = desktopNumber(from: lua) else {
            return nil
        }
        let candidates =
            goToDesktop([number])
            + moveToDesktopRows([number])
            + moveToDesktopFollowRows([number])
        return candidates.first { $0.lua == lua }
    }

    /// Parses desktop number from Lua command body.
    static func desktopNumber(from lua: String) -> Int? {
        guard
            let verb = verbPrefixes.first(where: {
                lua.hasPrefix($0)
            }),
            lua.hasSuffix(")")
        else { return nil }
        let body = lua.dropFirst(verb.count).dropLast()
        guard body.allSatisfy(\.isNumber) else { return nil }
        return Int(body)
    }

    /// Derived verb prefixes for desktop Lua commands.
    private static let verbPrefixes: [String] = {
        let sentinel = 0
        return
            (goToDesktop([sentinel])
            + moveToDesktopRows([sentinel])
            + moveToDesktopFollowRows([sentinel]))
            .map { String($0.lua.prefix { $0 != "(" }) + "(" }
    }()

    /// Formats desktop number argument for Lua commands.
    static func desktopArg(_ number: Int) -> String {
        String(number)
    }

    /// `DesktopGlyph.symbol` is the one copy of the Desktop-row
    /// glyph — a second literal here would claim these rows
    /// picture a Desktop while nothing holds it.
    private static let desktopIcon = DesktopGlyph.symbol
}
