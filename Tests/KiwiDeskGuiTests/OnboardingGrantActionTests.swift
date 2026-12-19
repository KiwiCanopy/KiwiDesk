import Foundation
import Testing

/// The tour's grant page shows one button at a time (owner,
/// 2026-12-17): no later step stands greyed beside the one to press,
/// no button takes over another's action, and Continue ignores the
/// rest of the press that started tiling (#3959).
@Suite("Onboarding grant page: one button at a time")
struct OnboardingGrantActionTests {
    @Test("each state draws exactly its own button")
    func oneButtonPerState() throws {
        let source = SourceScan.stripComments(
            try String(
                contentsOf: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Onboarding/"
                            + "OnboardingView+Grant.swift"
                    ),
                encoding: .utf8
            )
        ).filter { !$0.isWhitespace }
        let start = try #require(
            source.range(of: "vargrantActions:someView{")
        )
        let end = try #require(
            source.range(
                of: "vargrantRoute:",
                range: start.upperBound..<source.endIndex
            )
        )
        let body = String(source[start.upperBound..<end.lowerBound])
        let heads = [
            "if!model.isTrusted{",
            "}elseif!model.hasStartedTiling{",
            "}else{",
        ]
        let acts = [
            "model.onOpenSettings()",
            "model.startTiling()",
            "model.continueAfterAccessibility()",
        ]
        #expect(body.hasPrefix(heads[0]))
        var rest = body.dropFirst(heads[0].count)
        for (index, act) in acts.enumerated() {
            var branch = rest
            if index + 1 < heads.count {
                let next = try #require(rest.range(of: heads[index + 1]))
                branch = rest[..<next.lowerBound]
                rest = rest[next.upperBound...]
            }
            // Counted apart from the style, whose name ends in it.
            let buttons = branch.replacingOccurrences(
                of: ".kiwiProminentButton()",
                with: ""
            )
            #expect(
                buttons.components(separatedBy: "Button(").count == 2,
                "\(act)"
            )
            // The shared button states its own look and Return.
            let look =
                act.contains("continueAfter")
                ? ["OnboardingContinueButton(model:model){"]
                : [
                    ".kiwiProminentButton()",
                    ".keyboardShortcut(.defaultAction)",
                ]
            for once in [act] + look {
                #expect(
                    branch.components(separatedBy: once).count == 2,
                    "\(act): \(once)"
                )
            }
            #expect(!branch.contains(".disabled("), "\(act)")
        }
    }
}
