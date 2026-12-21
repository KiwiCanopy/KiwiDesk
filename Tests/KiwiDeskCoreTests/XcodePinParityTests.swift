import Foundation
import Testing

/// Every workflow selects the one Xcode `release.yml`'s `XCODE`
/// names (packaging-and-release-ci.md): a green PR stream vouches
/// for the compiler a release ships with only while the pins
/// agree, and a bump that edits one file stays green everywhere
/// else. The per-job walk also holds each macOS job to a timeout
/// of its own.
@Suite("Xcode pin parity and macOS job bounds")
struct XcodePinParityTests {
    private static let fallback = "/Applications/Xcode.app"

    /// The workflows holding a job not on Ubuntu, by file name: any
    /// other image is macOS, whatever its label.
    private func macWorkflows() throws -> [String: String] {
        var out: [String: String] = [:]
        for name in try workflowFileNames() {
            let text = try workflowSource(name)
            let images = text.components(separatedBy: "\n    runs-on: ")
                .dropFirst()
            if images.contains(where: { !$0.hasPrefix("ubuntu-") }) {
                out[name] = text
            }
        }
        return out
    }

    /// Every `xcode-select -s` target in `text`, in order.
    private func targets(in text: String) -> [String] {
        text.components(separatedBy: "xcode-select -s ").dropFirst()
            .map {
                String($0.prefix { !$0.isWhitespace && $0 != ";" })
            }
    }

    /// Every job not on Ubuntu, by id. Per job, since a whole-file
    /// count passes with one job left out; never empty, so a reader
    /// cannot pass having read none.
    private func macJobs(
        in text: String,
        of name: String
    ) throws -> [(id: String, block: String)] {
        let jobs = CiPathFilterTests.jobIDs(in: text).compactMap { id in
            CiPathFilterTests.jobBlock(id, in: text).map { (id, $0) }
        }.filter {
            $0.1.contains("runs-on:") && !$0.1.contains("runs-on: ubuntu-")
        }
        try #require(!jobs.isEmpty, "\(name): no macOS job read")
        return jobs
    }

    private func count(of needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }

    private func releasePin() throws -> String {
        let text = try workflowSource("release.yml")
        let line = try #require(
            text.components(separatedBy: "\n")
                .first { $0.hasPrefix("  XCODE: ") }
        )
        return String(line.dropFirst("  XCODE: ".count))
            .trimmingCharacters(in: .whitespaces)
    }

    @Test("every macOS job selects the release pin")
    func everyJobSelectsThePin() throws {
        let pin = try releasePin()
        #expect(pin.hasPrefix("/Applications/Xcode_"))
        let workflows = try macWorkflows()
        #expect(workflows["release.yml"] != nil)
        for (name, text) in workflows {
            let found = targets(in: text)
            #expect(!found.isEmpty, "\(name) selects no Xcode")
            for job in try macJobs(in: text, of: name) {
                #expect(
                    !targets(in: job.block).isEmpty,
                    "\(name) ▸ \(job.id) selects no Xcode"
                )
            }
            for target in found where target != Self.fallback {
                #expect(
                    target == pin || target == #""$XCODE""#,
                    "\(name) selects \(target), release pins \(pin)"
                )
            }
        }
    }

    /// GitHub's default lets a hung job hold a runner for 6 h.
    @Test("every macOS job bounds its own run")
    func everyJobHasATimeout() throws {
        let workflows = try macWorkflows()
        #expect(workflows["ci.yml"] != nil)
        for (name, text) in workflows {
            for job in try macJobs(in: text, of: name) {
                #expect(
                    job.block.contains("\n    timeout-minutes: "),
                    "\(name) ▸ \(job.id) runs on macOS with no timeout"
                )
            }
        }
    }

    @Test("a fallback is CI's alone, and it warns")
    func fallbackWarns() throws {
        for (name, text) in try macWorkflows() {
            let fallbacks = targets(in: text)
                .filter { $0 == Self.fallback }.count
            if name == "release.yml" {
                #expect(fallbacks == 0, "release.yml falls back")
                continue
            }
            #expect(
                fallbacks
                    == count(of: "if ! sudo xcode-select -s ", in: text),
                "\(name): a fallback outside the guarded branch"
            )
            #expect(
                fallbacks
                    <= count(of: "::warning::Xcode_", in: text),
                "\(name): a fallback that does not warn"
            )
        }
    }
}
