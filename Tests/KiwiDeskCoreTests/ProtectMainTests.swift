import Foundation
import Testing

/// `scripts/protect-main.sh` replaces the whole protection of `main`,
/// so a setting it leaves out is taken off: who may merge has to be in
/// what it sends. It runs here over a fake `gh`.
@Suite("protect-main.sh keeps who may merge into main")
struct ProtectMainTests {
    /// The script's run, and what it sent as the protection of `repo`'s
    /// `main`, if anything. With no `ownerType` that one call fails.
    private func run(
        ownerType: String?,
        repo: String? = nil
    ) throws -> (status: Int32, sent: [String: Any]?) {
        let files = FileManager.default
        let root =
            testTemporaryDirectory
            .appendingPathComponent("protect-\(UUID().uuidString)")
        defer { try? files.removeItem(at: root) }
        try files.createDirectory(
            at: root,
            withIntermediateDirectories: true
        )
        let target = repo ?? "KiwiCanopy/KiwiDesk"
        let answer = ownerType.map { "echo \($0)" } ?? "exit 1"
        let fake = root.appendingPathComponent("gh")
        try """
        #!/bin/bash
        case "$*" in
        "api repos/\(target) --jq .visibility") echo public ;;
        "api repos/\(target) --jq .owner.type") \(answer) ;;
        *repos/\(target)/branches/main/protection*) cat > "$SENT" ;;
        esac
        """.write(to: fake, atomically: true, encoding: .utf8)
        try files.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: fake.path
        )
        let body = root.appendingPathComponent("sent.json")
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = root.path + ":/usr/bin:/bin"
        environment["SENT"] = body.path
        let script = scriptFixtureRepoRoot()
            .appendingPathComponent("scripts/protect-main.sh")
        let run = try spawn(
            "/bin/bash",
            [script.path] + [repo].compactMap { $0 },
            environment: environment
        )
        guard files.fileExists(atPath: body.path) else {
            return (run.status, nil)
        }
        let json = try JSONSerialization.jsonObject(
            with: Data(contentsOf: body)
        )
        return (run.status, try #require(json as? [String: Any]))
    }

    /// The list is spelled here too, so that a name joining the script
    /// alone fails: it is the owner's to widen.
    @Test("only the owner's account may merge, and no team or app")
    func onlyTheOwnerMerges() throws {
        let sent = try #require(run(ownerType: "Organization").sent)
        let limit = try #require(sent["restrictions"] as? [String: [String]])
        #expect(limit == ["users": ["hajiboy95"], "teams": [], "apps": []])
        #expect(sent["enforce_admins"] as? Bool == true)
    }

    /// GitHub refuses the setting there, and with it the whole call.
    @Test("a repository a person owns is sent no restriction")
    func personalRepositoryHasNone() throws {
        let sent = try #require(
            run(ownerType: "User", repo: "someone/KiwiDesk").sent
        )
        #expect(sent["restrictions"] is NSNull)
    }

    /// Read as "no organization", either would take the limit off.
    @Test(
        "an owner it cannot read stops it with nothing sent",
        arguments: [nil, "Enterprise"] as [String?]
    )
    func unreadOwnerSendsNothing(ownerType: String?) throws {
        let run = try run(ownerType: ownerType)
        #expect(run.status != 0)
        #expect(run.sent == nil)
    }

    /// An armed merge is its token's account's, and the secrets check
    /// reads the list off the script's own line.
    @Test("the secrets check compares the sync token with that list")
    func secretsCheckReadsTheList() throws {
        let scripts = scriptFixtureRepoRoot()
            .appendingPathComponent("scripts")
        let check = try String(
            contentsOf: scripts.appendingPathComponent(
                "check-automation-secrets"
            ),
            encoding: .utf8
        )
        #expect(check.contains("grep '^MERGERS=' "))
        #expect(check.contains("gh api user --jq .login"))
        let protect = try String(
            contentsOf: scripts.appendingPathComponent("protect-main.sh"),
            encoding: .utf8
        )
        #expect(
            protect.components(separatedBy: "\nMERGERS='[\"").count == 2
        )
    }
}
