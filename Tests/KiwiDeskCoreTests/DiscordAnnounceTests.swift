import Foundation
import Testing

/// `scripts/discord-announce` posts a published release's curated
/// block to Discord (#1627): the summary, Before you update, the
/// Spotlight rows where there are any and each section with its
/// count where there are not — never the generated list — closed
/// by a counted sentence linking the notes and how to update, cut
/// at a section boundary to fit an embed, and never failing the
/// release when the webhook is absent. Where the post runs is
/// `DiscordAnnounceWorkflowTests`'.
///
/// Driven through `--dry-run` over a releases fixture, so no test
/// touches the network or the webhook.
@Suite("Discord release announcement (#1627)")
struct DiscordAnnounceTests {
    private static let tag = "v9999.3.0"
    private static let url = "https://example.invalid/release"
    private static let notes = "[release notes](\(url))"
    private static let update =
        "KiwiDesk flags the update in its menu bar once it finds it; "
        + "to get it now, click the circular arrow (Check for updates) "
        + "at the foot of General in Settings."

    private func script() -> URL {
        scriptFixtureRepoRoot()
            .appendingPathComponent("scripts")
            .appendingPathComponent("discord-announce")
    }

    private func run(
        body: String,
        arguments: [String] = ["--dry-run"],
        environment: [String: String]? = nil,
        assets: [[String: Any]] = []
    ) throws -> ScriptRun {
        let release: [String: Any] = [
            "tag_name": Self.tag,
            "published_at": "2026-10-01T10:00:00Z",
            "draft": false,
            "html_url": Self.url,
            "body": body,
            "assets": assets,
        ]
        let file =
            testTemporaryDirectory
            .appendingPathComponent(
                "discord-releases-\(UUID().uuidString).json"
            )
        try JSONSerialization.data(withJSONObject: [release])
            .write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        return try runPythonScript(
            at: script(),
            arguments: ["--release", Self.tag, "--releases", file.path]
                + arguments,
            environment: environment
        )
    }

    private func embed(_ run: ScriptRun) throws -> [String: Any] {
        let object =
            try JSONSerialization
            .jsonObject(with: Data(run.stdout.utf8)) as? [String: Any]
        let embeds = object?["embeds"] as? [[String: Any]]
        return try #require(embeds?.first)
    }

    private static let body = """
        ## Highlights

        Both bars on one shelf. Profiles fit every screen setup.

        **Before you update:** your settings carry over.

        ### New

        - **One shelf** for both bars.
        - **Per setup** bindings.

        ### Fixed

        - **⌘W closes Settings.**

        ## What's Changed
        * fix(bars): something reviewers say by @someone
        """

    @Test("the post is the curated block, with counts")
    func postIsTheCuratedBlock() throws {
        let result = try run(body: Self.body)
        #expect(result.status == 0, "\(result.stderr)")
        let embed = try embed(result)
        let text = try #require(embed["description"] as? String)
        #expect(embed["title"] as? String == "KiwiDesk 9999.3.0")
        #expect(embed["url"] as? String == Self.url)
        #expect(text.hasPrefix("Both bars on one shelf."))
        #expect(text.contains("**Before you update:** your settings"))
        #expect(text.contains("**New · 2**\n- **One shelf** for both bars."))
        #expect(text.contains("**Fixed · 1**"))
        #expect(!text.contains("fix(bars)"))
        #expect(
            text.hasSuffix(
                "This release brings 2 additions and 1 fix — all of "
                    + "them in the \(Self.notes).\n\(Self.update)"
            )
        )
    }

    /// A release post must never ping the channel, whatever the
    /// notes happen to contain.
    @Test("the post mentions nobody")
    func noMentions() throws {
        let result = try run(body: Self.body)
        let object =
            try JSONSerialization
            .jsonObject(with: Data(result.stdout.utf8)) as? [String: Any]
        let mentions = object?["allowed_mentions"] as? [String: Any]
        #expect(mentions?["parse"] as? [String] == [])
    }

    /// Past the embed limit the post ends on a whole section and a
    /// line naming the cut sections with their counts and pointing
    /// at the full notes, never a cut sentence.
    @Test("a long body is cut at a section boundary")
    func longBodyCutAtSection() throws {
        // One section fits with room for the naming pointer; the
        // next does not, so the cut lands after it.
        let bullet = "- **A change** " + String(repeating: "word ", count: 50)
        let section = (1...12).map { _ in bullet }.joined(separator: "\n")
        let body = """
            ## Highlights

            A summary. And another sentence.

            ### New

            \(section)

            ### Improved

            \(section)

            ### Fixed

            \(section)
            """
        let result = try run(body: body)
        #expect(result.status == 0, "\(result.stderr)")
        let text = try #require(try embed(result)["description"] as? String)
        #expect(text.count <= 4096)
        #expect(text.contains("**New · 12**"))
        #expect(!text.contains("**Fixed · 12**"))
        // The closing line names exactly what was cut, with counts,
        // so a reader knows what is behind the link.
        let last = try #require(text.components(separatedBy: "\n\n").last)
        #expect(last.hasPrefix("**Also in this release:** "))
        #expect(last.hasSuffix("— full notes: \(Self.url)\n\(Self.update)"))
        #expect(last.contains("Fixed 12"))
        for shownSection in ["New", "Improved"]
        where text.contains("**\(shownSection) · 12**") {
            #expect(!last.contains("\(shownSection) 12"))
        }
        // Whole sections only: every bullet shown is complete.
        let shown = text.components(separatedBy: "- **A change**").count - 1
        #expect(shown % 12 == 0)
    }

    /// The head alone can pass the embed limit; it is clipped at
    /// a sentence so the pointer to the full notes still fits.
    @Test("a summary past the limit is clipped, not rejected")
    func longSummaryClipped() throws {
        let sentence = String(repeating: "word ", count: 30) + "end. "
        let body = """
            ## Highlights

            \(String(repeating: sentence, count: 40))

            ### New

            - **A change.**
            """
        let result = try run(body: body)
        #expect(result.status == 0, "\(result.stderr)")
        let text = try #require(try embed(result)["description"] as? String)
        #expect(text.count <= 4096)
        #expect(text.hasSuffix(Self.update))
        #expect(text.contains(Self.notes))
        // Cut at a sentence end, never mid-sentence.
        let summary = try #require(
            text.components(separatedBy: "\n\n").first
        )
        #expect(summary.hasSuffix("end."))
    }

    /// The channel knows the site and installed copies update
    /// themselves, so the post links the notes, never an image.
    @Test("the post carries no download link")
    func noDownloadLink() throws {
        let image = "https://example.invalid/KiwiDesk-9999.3.0.dmg"
        let result = try run(
            body: Self.body,
            assets: [
                [
                    "name": "KiwiDesk-9999.3.0.dmg",
                    "browser_download_url": image,
                ]
            ]
        )
        let text = try #require(try embed(result)["description"] as? String)
        #expect(!text.contains(image))
        #expect(!text.contains("Download"))
    }

    /// The webhook URL is the secret: a malformed one fails the
    /// post without being printed.
    @Test("a malformed webhook fails without printing it")
    func malformedWebhookNotPrinted() throws {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let result = try run(
            body: Self.body,
            arguments: [],
            environment: [
                "PATH": path,
                "DISCORD_RELEASE_WEBHOOK": "not-a-url secretvalue",
            ]
        )
        #expect(result.status != 0)
        #expect(!result.stderr.contains("secretvalue"))
        #expect(!result.stdout.contains("secretvalue"))
    }

    /// A fork's run or a rotated webhook must not fail the sync.
    @Test("no webhook skips with a notice and succeeds")
    func missingWebhookSkips() throws {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let result = try run(
            body: Self.body,
            arguments: [],
            environment: ["PATH": path]
        )
        #expect(result.status == 0, "\(result.stderr)")
        #expect(result.stdout.contains("was not announced"))
    }

    @Test("a body the parser refuses is not announced")
    func refusedBodyNotPosted() throws {
        let result = try run(body: "No curated block at all.")
        #expect(result.status != 0)
        #expect(result.stderr.contains("no `## Highlights` block"))
    }

    private static let nixLine =
        "Installed with Nix and Home Manager? Run "
        + "`nix flake update kiwicanopy && home-manager switch`."

    /// The flake's `source.json`, naming `version`, as a file.
    private func nixSource(_ version: String) throws -> URL {
        let file =
            testTemporaryDirectory
            .appendingPathComponent("nix-source-\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: ["version": version])
            .write(to: file)
        return file
    }

    /// Home Manager's update command closes the post only once the
    /// KiwiCanopy/nix flake lists the release (#2909 step 5).
    @Test("the Nix line follows when the flake lists the release")
    func nixLineWhenListed() throws {
        let source = try nixSource("9999.3.0")
        defer { try? FileManager.default.removeItem(at: source) }
        let result = try run(
            body: Self.body,
            arguments: ["--dry-run", "--nix-source", source.path]
        )
        #expect(result.status == 0, "\(result.stderr)")
        let text = try #require(try embed(result)["description"] as? String)
        #expect(text.hasSuffix("\(Self.update)\n\(Self.nixLine)"))
    }

    @Test("no Nix line while the flake names another version")
    func noNixLineWhenBehind() throws {
        let source = try nixSource("9999.2.0")
        defer { try? FileManager.default.removeItem(at: source) }
        let result = try run(
            body: Self.body,
            arguments: ["--dry-run", "--nix-source", source.path]
        )
        let text = try #require(try embed(result)["description"] as? String)
        #expect(text.hasSuffix(Self.update))
        #expect(!text.contains("home-manager"))
    }
}
