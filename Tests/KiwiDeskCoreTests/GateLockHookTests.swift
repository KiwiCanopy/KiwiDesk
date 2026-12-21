import Foundation
import Testing

/// `scripts/gate-hook` queues every heavy verify-gate step behind
/// `scripts/gate-lock`, so parallel sessions stop throttling the
/// machine. The heavy steps are DERIVED from the verify-gate
/// skill — a new `swift …` step the hook's pattern misses would
/// run unqueued and nothing else would notice.
@Suite("Gate hook queues the skill's heavy steps")
struct GateLockHookTests {
    @Test("every `swift` skill step is wrapped whole")
    func heavySkillStepsAreQueued() throws {
        let steps = try VerifyGateParityTests().skillSteps()
            .filter { $0.hasPrefix("swift ") }
        #expect(steps.count >= 3, "scraped too few swift steps")
        for step in steps {
            for command in [step, "cd Sources && \(step) | tail"] {
                let wrapped = try #require(
                    try rewrite(command),
                    "gate-hook let `\(command)` run unqueued"
                )
                #expect(
                    wrapped.hasSuffix(
                        "gate-lock bash -c '\(command)'"
                    )
                )
            }
        }
    }

    /// The ratchet's wrapper reaches the same compile, so it queues
    /// too, read off the skill's own check, and the normal permission
    /// check judges it: nothing here widens `PLAIN`.
    @Test("a step through the warning gate is queued too")
    func ratchetedStepsAreQueued() throws {
        let skill = try String(
            contentsOf: scriptFixtureRepoRoot().appendingPathComponent(
                ".claude/skills/verify-gate/SKILL.md"
            ),
            encoding: .utf8
        )
        let fenced = skill.components(separatedBy: "```")
            .enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
        let check = try #require(
            fenced.first { $0.contains("scripts/warning-gate") },
            "the skill no longer shows the ratchet check"
        )
        for command in [
            check.trimmingCharacters(in: .whitespacesAndNewlines),
            "scripts/warning-gate swift build --build-tests",
            "./scripts/warning-gate swift test --skip ExecTests",
            "/abs/scripts/warning-gate swift test",
            "cd x && scripts/warning-gate swift test",
        ] {
            #expect(try rewrite(command) != nil, "\(command)")
            #expect(try decision(command) == nil, "\(command)")
        }
        #expect(try rewrite("scripts/warning-gate true") == nil)
    }

    /// A prefix runs the step all the same, so it queues all the
    /// same; the normal check judges it (#4142).
    @Test("a step behind a command prefix is queued too")
    func prefixedStepsAreQueued() throws {
        for command in [
            "env K=1 swift test", "env -i K=1 swift build",
            "nice swift test", "nice -n 5 swift test",
            "time swift test", "/usr/bin/time -l swift test",
            "command swift test", "exec swift test",
            "env -u FOO swift test", "env -C dir swift build",
            "/usr/bin/time -o t swift test", "nohup swift test",
            "xcrun swift build", "caffeinate -i swift test",
            "cd x && env K=1 nice swift test --filter A",
        ] {
            let wrapped = try #require(
                try rewrite(command),
                "gate-hook let `\(command)` run unqueued"
            )
            #expect(wrapped.hasSuffix("gate-lock bash -c '\(command)'"))
            #expect(try decision(command) == nil, "\(command)")
        }
        #expect(try rewrite("env | grep swift") == nil)
        #expect(try rewrite("time make") == nil)
    }

    @Test("a queued command is never queued twice")
    func alreadyLockedPassesThrough() throws {
        #expect(try rewrite("scripts/gate-lock swift test") == nil)
    }

    @Test("a heavy step inside a quoted argument is not one")
    func quotedMentionPassesThrough() throws {
        #expect(try rewrite("grep -n \"swift test\" x") == nil)
    }

    /// A heredoc body is text a command writes, not a step it runs;
    /// a heavy step after the closing delimiter still is (#4175).
    @Test("a heredoc body never queues, a step after it does")
    func heredocBodyIsNotAStep() throws {
        for command in [
            "cat > t.sh <<'E'\nswift test --filter X\nE",
            "cat > t.sh <<E\ncd x && swift build\nE\necho ok",
            "cat <<-E > t.sh\n\tswift test\n\tE",
            "cat <<A > a; cat <<B > b\nswift test\nA\nswift build\nB",
            "cat <<\\E > t.sh\nswift test\nE",
            "cat <<E'OF' > t.sh\nswift test\nEOF",
            "cd . && cat > r.sh <<'E'\nswift test\nE\ngit add .",
            "cat > ./r.sh <<'E'\nswift test\nE\nfind . -name r.sh",
            "git commit -m \"$(cat <<'E'\nswift test\nE\n)\"",
        ] {
            #expect(try rewrite(command) == nil, "\(command)")
        }
        // A shell runs its heredoc, and a false opener hides nothing.
        for command in [
            "cat > t.sh <<'E'\necho hi\nE\nswift test",
            "cat <<E > t.sh\nswift test\nE\ncd x && swift build",
            "cat <<-E > t.sh\n\tx\n\tE\nswift test",
            "cat <<A > a; cat <<B > b\nx\nA\ny\nB\nswift test",
            "cat <<<x\nswift test",
            "bash <<'E'\nswift test\nE",
            "cd x && sh -s <<E\nswift build\nE",
            "cat <<'E' | bash\nswift test\nE",
            "{ cat <<'E'\nswift test\nE\n} | bash",
            "cat <<E > r.sh\nswift test\nE\nbash r.sh",
            "cat <<E > r.sh\nswift test\nE\nchmod +x r.sh && ./r.sh",
            "cat <<E | $SHELL\nswift test\nE",
            "cat <<E > r.sh\nswift test\nE\n. ./r.sh",
            "cat <<E > r.sh\nswift test\nE\nnice -n 5 ./r.sh",
            "cat <<E > r.sh\nswift test\nE\ncommand . r.sh",
            "cat <<E > r.sh\nswift test\nE\ncd x;. r.sh",
            "source /dev/stdin <<E\nswift test\nE",
            "grep -n '<<E' f\nswift test",
            "echo $((1<<2))\nswift test",
            "# note <<E\nswift test",
        ] {
            #expect(try rewrite(command) != nil, "\(command)")
        }
    }

    /// Permission rules judge the REWRITTEN command, so the hook
    /// approves a plain step itself — and nothing a shell could
    /// chain, expand or redirect, which a text rule on the wrapped
    /// `bash -c '…'` could not tell apart.
    @Test("a plain skill step is approved, never a compound one")
    func onlyPlainStepsAreApproved() throws {
        let steps = try VerifyGateParityTests().skillSteps()
            .filter { $0.hasPrefix("swift ") }
        #expect(steps.count >= 3, "scraped too few swift steps")
        for step in steps {
            #expect(try decision(step) == "allow", "\(step)")
        }
        for command in [
            "swift test; rm x", "cd x && swift test",
            "swift test | tail", "swift test > out",
            "swift test --filter 'A|B'", "swift test $(evil)",
            "FOO=1 swift build", "./scripts/release.sh 1.0",
        ] {
            #expect(try rewrite(command) != nil, "\(command)")
            #expect(try decision(command) == nil, "\(command)")
        }
    }

    /// A leading wait is the caller's wait for the slot; inside the
    /// wrapper it would set the gated command's own variable and
    /// leave the gate on its default (#4140).
    @Test("a leading gate wait reaches the wrapper, and only that")
    func leadingWaitReachesTheWrapper() throws {
        let lifted = try #require(
            try rewrite("KIWIDESK_GATE_WAIT=60 swift test")
        )
        #expect(lifted.hasPrefix("KIWIDESK_GATE_WAIT=60 "), "\(lifted)")
        #expect(lifted.hasSuffix("gate-lock bash -c 'swift test'"))
        #expect(
            try decision("KIWIDESK_GATE_WAIT=60 swift test") == "allow"
        )
        #expect(try message("KIWIDESK_GATE_WAIT=60 swift test") == nil)
        for command in [
            "KIWIDESK_GATE_WAIT=1h swift test",
            "cd x && KIWIDESK_GATE_WAIT=60 swift test",
            "FOO=1 KIWIDESK_GATE_WAIT=60 swift test",
            "export KIWIDESK_GATE_WAIT=60; swift test",
            "KIWIDESK_GATE_WAIT=60 && swift test",
            "KIWIDESK_GATE_WAIT=60 ; swift test",
        ] {
            let kept = try #require(try rewrite(command), "\(command)")
            #expect(!kept.hasPrefix("KIWIDESK"), "\(command)")
            #expect(
                try message(command)?.contains("had no effect") == true,
                "\(command)"
            )
        }
        for name in ["KIWIDESK_GATE_DIR=/x", "KIWIDESK_GATE_LOCK_HELD=1"] {
            let kept = try #require(try rewrite("\(name) swift test"))
            #expect(!kept.hasPrefix("KIWIDESK"), "\(name)")
        }
    }

    /// A chained edit or setup waits for the slot too, which the
    /// caller would not guess from the step it can see.
    @Test("a command of more than one step is told it queues whole")
    func compoundCommandIsTold() throws {
        for command in [
            "swift test | tail", "cd x && swift test",
            "swift test\ngit status", "swift test <<E\nx\nE",
            "swift test &",
        ] {
            #expect(
                try message(command)?.contains("whole command") == true,
                "\(command)"
            )
        }
        for command in [
            "swift test", "swift test --filter 'A|B'",
            "FOO=1 swift build", "KIWIDESK_GATE_WAIT=60 swift test",
            "swift test 2>&1", "swift test > out",
        ] {
            #expect(try message(command) == nil, "\(command)")
        }
        // Naming the variable is not setting it.
        #expect(
            try message("grep KIWIDESK_GATE_WAIT f; swift test")?
                .contains("had no effect") == false
        )
    }

    /// The rewritten command, or nil when the hook passes the
    /// call through. The rest of the tool input must survive.
    private func rewrite(_ command: String) throws -> String? {
        guard let specific = try hookOutput(command) else {
            return nil
        }
        let updated = try #require(
            specific["updatedInput"] as? [String: Any]
        )
        #expect(updated["timeout"] as? Int == 600_000)
        #expect(updated["run_in_background"] as? Bool == true)
        return updated["command"] as? String
    }

    /// The hook's own permission verdict, nil when it leaves the
    /// normal check to judge.
    private func decision(_ command: String) throws -> String? {
        try hookOutput(command)?["permissionDecision"] as? String
    }

    /// The hook's note to the caller, nil when it has none.
    private func message(_ command: String) throws -> String? {
        try fullOutput(command)?["systemMessage"] as? String
    }

    private func hookOutput(
        _ command: String
    ) throws -> [String: Any]? {
        guard let output = try fullOutput(command) else { return nil }
        return try #require(
            output["hookSpecificOutput"] as? [String: Any]
        )
    }

    private func fullOutput(
        _ command: String
    ) throws -> [String: Any]? {
        let event: [String: Any] = [
            "tool_name": "Bash",
            "tool_input": [
                "command": command, "timeout": 600_000,
                "run_in_background": true,
            ],
        ]
        let input =
            testTemporaryDirectory
            .appendingPathComponent("gate-hook-\(UUID()).json")
        try JSONSerialization.data(withJSONObject: event)
            .write(to: input)
        defer { try? FileManager.default.removeItem(at: input) }
        let hook = scriptFixtureRepoRoot()
            .appendingPathComponent("scripts/gate-hook")
        let run = try spawn(
            "/bin/sh",
            [
                "-c", "exec python3 \"$0\" < \"$1\"", hook.path,
                input.path,
            ]
        )
        #expect(run.status == 0, "\(run.stderr)")
        guard !run.stdout.isEmpty else { return nil }
        return try #require(
            try JSONSerialization.jsonObject(
                with: Data(run.stdout.utf8)
            ) as? [String: Any]
        )
    }
}
