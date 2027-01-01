import Foundation

/// The held keys and the filed sizes of a `TestDeskStub`, for what
/// `scripts/test-desk` gives back at its end.
extension TestDeskStub {
    /// Holds the modifier `keys` down, last touched `idle` seconds ago.
    func hold(_ keys: [Int], idle: Int) throws {
        try Data(keys.map { "\($0) " }.joined().utf8)
            .write(to: root.appendingPathComponent("held"))
        try Data("\(idle).5\n".utf8)
            .write(to: root.appendingPathComponent("idle"))
    }

    /// What `hold` still holds.
    var held: [String] {
        let file = root.appendingPathComponent("held")
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// The sizes `up` filed for `down`, and the `get_state` answer of a
    /// stub: it runs `cat`, in this folder.
    var sizes: URL { root.appendingPathComponent("kiwidesk-test-desk.sizes") }
    var state: URL { root.appendingPathComponent("get_state") }

    /// Stands in for scripts/desk-io over `hold`'s files. With a file
    /// `sticks` it reads as held from the second `keys` on.
    static let fakeIO = #"""
        #!/bin/bash
        cd "$STUB_DIR" || exit 1
        case "$1" in
        frames) echo '{"7": [748, 900]}' ;;
        idle) cat idle 2> /dev/null || echo 9999 ;;
        keys)
            cat held 2> /dev/null
            [ -f sticks ] && mv sticks held
            exit 0 ;;
        release)
            shift
            [ "$#" -eq 0 ] && { rm -f held; exit 0; }
            for key in "$@"; do
                sed -i '' "s/$key //" held
            done ;;
        esac
        """#
}
