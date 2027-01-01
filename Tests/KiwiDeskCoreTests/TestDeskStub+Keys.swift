import Foundation

/// The held keys and the filed sizes of a `TestDeskStub`, for what
/// `scripts/test-desk` gives back at its end.
extension TestDeskStub {
    private var held: URL { root.appendingPathComponent("held") }

    /// Holds Control down, last touched `idle` seconds ago.
    func holdControl(idle: Int) throws {
        try Data("held\n".utf8).write(to: held)
        try Data("\(idle).500\n".utf8)
            .write(to: root.appendingPathComponent("idle"))
    }

    /// Leaves Control held after the next look at it, as a
    /// `focus_desktop` of KiwiDesk 6.4.0 does.
    func sticksControl() throws {
        try Data("held\n".utf8)
            .write(to: root.appendingPathComponent("sticks"))
    }

    var controlHeld: Bool {
        FileManager.default.fileExists(atPath: held.path)
    }

    /// The sizes `up` filed for `down`, and the `get_state` answer of a
    /// stub: it runs `cat`, in this folder.
    var sizes: URL { root.appendingPathComponent("kiwidesk-test-desk.sizes") }
    var state: URL { root.appendingPathComponent("get_state") }

    /// What `list_windows 1` answers: `cat` reads both words as files.
    func tiles(_ answer: String) throws {
        for (name, text) in [("list_windows", answer), ("1", "")] {
            try Data(text.utf8).write(to: root.appendingPathComponent(name))
        }
    }

    /// How often `down` let a reopened KiwiDesk settle.
    var settles: Int {
        let log = root.appendingPathComponent("settles")
        let text = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").count
    }

    /// sleep(1), noting each settle of one second.
    static let fakeSleep = #"""
        #!/bin/sh
        [ "$1" = 1 ] && echo 1 >> "$STUB_DIR/settles"
        exec /bin/sleep "$1"
        """#

    /// Stands in for scripts/desk-io over the files above.
    static let fakeIO = #"""
        #!/bin/bash
        cd "$STUB_DIR" || exit 1
        case "$1" in
        frames) echo '{"7": [748, 900], "8": [748, 900]}' ;;
        desktops) echo '[{"display": null, "numbers": [1], "shown": 1}]' ;;
        idle) cat idle 2> /dev/null || echo 9999 ;;
        control)
            cat held 2> /dev/null
            [ -f sticks ] && mv sticks held
            exit 0 ;;
        release) rm -f held ;;
        esac
        """#
}
