import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The CLI's human lines for a `delete_space` whose Space comes
/// back on the next load (#1509): one per `declared_in` source,
/// none for any other payload.
@Suite("CLI declared_in notes (#1509)")
struct CLIDeclaredInNoteTests {
    private func payload(_ sources: [String]) -> JSONValue {
        .object([
            "declared_in": .array(sources.map { .string($0) })
        ])
    }

    @Test("each source gets its own line, in payload order")
    func oneLinePerSource() {
        let notes = CLIOutput.declaredInNotes(
            payload([
                "profile:Work", "standard:Developer", "init.lua",
            ])
        )
        #expect(
            notes == [
                "removed from the live layout but still in "
                    + "saved profile \"Work\" — "
                    + "delete it with scope profile to remove it there too",
                "still composed by the built-in \"Developer\" "
                    + "standard — save a profile to make this durable",
                "still created by init.lua — "
                    + "remove the call that creates it",
            ]
        )
    }

    @Test("a payload without the key prints nothing")
    func otherPayloadsAreSilent() {
        let other = JSONValue.object(["space_id": .string("3")])
        #expect(CLIOutput.declaredInNotes(other).isEmpty)
        #expect(CLIOutput.declaredInNotes(.null).isEmpty)
    }

    /// A shared write the live profile's own value outranks (#4424).
    @Test("a shared write that changes nothing now says so")
    func heldSharedWrite() {
        func note(_ profile: JSONValue, _ inEffect: Bool) -> String? {
            CLIOutput.reachNote(
                .object([
                    "reach": .string("shared"),
                    "profile": profile,
                    "in_effect": .bool(inEffect),
                ])
            )
        }
        #expect(
            note(.string("Work"), false)
                == "note: changed the shared value; profile \"Work\" "
                + "keeps its own, so nothing changes now"
        )
        #expect(note(.string("Work"), true) == nil)
        #expect(note(.null, true) == nil)
        #expect(CLIOutput.reachNote(.null) == nil)
    }

    /// A source this CLI does not know is still said, never
    /// swallowed — the hint's promise is every re-creator.
    @Test("an unknown source is named rather than dropped")
    func unknownSourceIsNamed() {
        #expect(
            CLIOutput.declaredInNotes(payload(["elsewhere"]))
                == ["still declared in elsewhere"]
        )
    }
}
