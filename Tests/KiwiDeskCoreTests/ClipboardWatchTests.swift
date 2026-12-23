import Foundation
import Testing

@testable import KiwiDeskCore

/// Which pasteboard change is read, judged tick by tick (#4167).
@Suite("Clipboard watch (#4167)")
struct ClipboardWatchTests {
    private typealias Sighting = ClipboardWatch.Sighting
    private static let editor = "com.example.editor"
    private static let vault = "com.bitwarden.desktop"

    /// The change the second of two ticks shows.
    private func change(
        _ before: Sighting,
        _ after: Sighting,
        skipping listed: [String] = [],
        own: Int? = nil
    ) -> ClipboardWatch.Change? {
        var watch = ClipboardWatch()
        _ = watch.change(at: before, skipping: listed)
        if let own { watch.noteOwnWrite(own) }
        return watch.change(at: after, skipping: listed)
    }

    private func at(
        _ count: Int,
        _ app: String? = editor,
        secure: Bool = false
    ) -> Sighting {
        Sighting(
            count: count,
            app: app.map { AppRef(bundleID: $0, name: "") },
            isSecure: secure
        )
    }

    @Test("What was copied before the first tick is not recorded")
    func baseline() {
        var watch = ClipboardWatch()
        #expect(watch.change(at: at(7), skipping: []) == nil)
        #expect(watch.change(at: at(7), skipping: []) == nil)
        #expect(
            watch.change(at: at(8), skipping: [])
                == .init(count: 8, app: Self.editor)
        )
        #expect(watch.change(at: at(8), skipping: []) == nil)
    }

    @Test("A copy is filed under the app in front before the switch")
    func sourceApp() {
        #expect(change(at(1), at(2, "com.example.b"))?.app == Self.editor)
        #expect(
            change(at(1, nil), at(2, "com.example.b"))?.app
                == "com.example.b"
        )
    }

    @Test("Secure input at either tick skips the copy")
    func secureInput() {
        #expect(change(at(1, secure: true), at(2)) == nil)
        #expect(change(at(1), at(2, secure: true)) == nil)
    }

    @Test("A skipped app in front at either tick skips the copy")
    func skippedApps() {
        #expect(change(at(1, Self.vault), at(2)) == nil)
        #expect(change(at(1), at(2, Self.vault)) == nil)
        #expect(change(at(1, "COM.Bitwarden.Desktop"), at(2)) == nil)
        #expect(change(at(1), at(2), skipping: [Self.editor]) == nil)
        #expect(change(at(1), at(2), skipping: ["com.example"]) != nil)
    }

    @Test("A skipped copy stays skipped once its app is gone")
    func skippedForGood() {
        var watch = ClipboardWatch()
        _ = watch.change(at: at(1, Self.vault), skipping: [])
        #expect(watch.change(at: at(2, Self.vault), skipping: []) == nil)
        #expect(watch.change(at: at(2), skipping: []) == nil)
        #expect(watch.change(at: at(2), skipping: []) == nil)
        #expect(watch.change(at: at(3), skipping: []) != nil)
    }

    @Test("KiwiDesk's own write is passed over, a later one is not")
    func ownWrite() {
        #expect(change(at(1), at(2), own: 2) == nil)
        #expect(change(at(1), at(3), own: 2)?.count == 3)
    }

    @Test("Every app the ruling names is built in")
    func builtIns() {
        for app in [
            "com.1password.1password", "com.bitwarden.desktop",
            "com.apple.keychainaccess", "com.apple.Passwords",
        ] {
            let ref = AppRef(bundleID: app, name: "")
            #expect(ClipboardSkipRules.skips(app: ref, adding: []))
        }
        #expect(!ClipboardSkipRules.skips(app: nil, adding: []))
    }

    @Test("An app with no bundle ID is skipped by its name, #3211")
    func namedApp() {
        let tool = AppRef(bundleID: nil, name: "Secrets")
        #expect(ClipboardSkipRules.skips(app: tool, adding: ["secrets"]))
        #expect(!ClipboardSkipRules.skips(app: tool, adding: []))
        var watch = ClipboardWatch()
        _ = watch.change(
            at: .init(count: 1, app: tool, isSecure: false),
            skipping: []
        )
        let change = watch.change(at: at(2), skipping: [])
        // Filed under no app, never under a process name.
        #expect(change != nil && change?.app == nil)
    }
}
