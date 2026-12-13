import Foundation
import Testing

/// `.github/workflows/looks-schema.yml` (#3892): on a published
/// release it asks KiwiCanopy/KiwiDesk-Looks to sync its look
/// vocabulary, and a missing token never fails the release.
@Suite("Looks schema dispatch workflow")
struct LooksSchemaDispatchWorkflowTests {
    static let file = "looks-schema.yml"

    @Test("it runs on publication, never on a draft or a tag push")
    func trigger() throws {
        let yaml = try workflowSource(Self.file)
        #expect(yaml.contains("release:\n    types: [published]"))
        #expect(!yaml.contains("push:"))
    }

    /// A manual retry names a tag that may still be a draft's.
    @Test("a manual run refuses a draft's tag")
    func refusesDrafts() throws {
        let yaml = try workflowSource(Self.file)
        let check = try workflowStep("Check the tag", in: yaml)
        #expect(check.contains("releases/tags/$TAG"))
        let draft = try #require(
            check.range(of: "if [ \"$DRAFT\" != false ]; then")
        )
        let end = try #require(
            check.range(of: "fi", range: draft.upperBound..<check.endIndex)
        )
        #expect(check[draft.upperBound..<end.lowerBound].contains("exit 1"))
    }

    /// The gallery's sync listens for this event name and reads
    /// the tag from this payload key; a rename on either side
    /// strands the sync until its weekly backstop.
    @Test("it sends the gallery's event with the tag")
    func dispatch() throws {
        let yaml = try workflowSource(Self.file)
        let send = try workflowStep("Send the dispatch", in: yaml)
        #expect(
            send.contains("gh api repos/KiwiCanopy/KiwiDesk-Looks/dispatches")
        )
        // Continuations are joined, so the space ends the name.
        #expect(send.contains("-f event_type=kiwidesk-release "))
        #expect(send.contains("-f \"client_payload[tag]=$TAG\""))
    }

    @Test("a missing token warns and passes")
    func missingTokenSkips() throws {
        let yaml = try workflowSource(Self.file)
        let send = try workflowStep("Send the dispatch", in: yaml)
        #expect(send.contains("GH_TOKEN: ${{ secrets.LOOKS_DISPATCH_TOKEN }}"))
        let guardRange = try #require(
            send.range(of: "if [ -z \"$GH_TOKEN\" ]; then")
        )
        let skip = try #require(
            send.range(
                of: "exit 0",
                range: guardRange.upperBound..<send.endIndex
            )
        )
        let call = try #require(send.range(of: "gh api repos/"))
        #expect(
            send[guardRange.upperBound..<skip.lowerBound]
                .contains("::warning::")
        )
        #expect(skip.upperBound <= call.lowerBound)
        let uses =
            yaml.components(separatedBy: "secrets.LOOKS_DISPATCH_TOKEN")
            .count - 1
        #expect(uses == 1)
    }
}
