import Testing

/// Quoted text is data where every command in the line only writes
/// or searches text (#4195).
extension GateLockHookTests {
    @Test("a heavy step in text a command writes never queues")
    func quotedTextIsNotAStep() throws {
        for command in [
            "grep -n \"swift test\" x",
            "git commit -m \"a\nswift test\nb\"",
            "git commit -m 'x\n\nswift test --filter A'",
            "git -C \"$D\" commit -m \"a; swift test\"",
            "git add -A && git commit -m \"a; swift test\"",
            "gh pr create \\\n  --body \"a\nswift test\"",
            "echo \"a; swift test\"",
            "echo \"bash; swift test\"",
            "echo \"a \\\"b\\\"; swift test\"",
            "rg \"a$|swift test\" ./Sources 2>/dev/null | head -5",
            "grep -E \"a|swift test\" \"$F\" ${G} > out",
            "git commit -m \"$(cat <<'E'\ndon't\nswift test\nE\n)\"",
        ] {
            #expect(try rewrite(command) == nil, "\(command)")
        }
    }

    /// Anything off the text-only list keeps the line whole: a
    /// substitution, a runner, a variable another command may run,
    /// an escape that moves where a quote opens.
    @Test("a heavy step that may run through quotes is queued")
    func quotedStepThatMayRunIsQueued() throws {
        for command in [
            "echo \"$(swift test)\"",
            "echo \"$(echo \"a b\"; swift test)\"",
            "echo \"a; b\"; swift test",
            "echo \"it's\"; swift test # it's",
            "echo it\\'s; swift test",
            "echo '\\'; swift test",
            "echo 'x; swift test",
            "echo \\$'a\\'; swift test; echo 'x' # '",
            "cat a\\ #'x\necho '; swift test; echo 'y' '",
            "echo \"${x//'\"'/}\"; swift test; echo \"${y//'\"'/}\"",
            "echo \"`echo \\\"it's\\\"; swift test; echo \\\"it's\\\"`\"",
            "# don't\nswift test # it's",
            "cat ./x <<E\necho '\nE\nswift test\necho 'x",
            "bash -c \"cd x; swift test\"",
            "eval \"a; swift test\"",
            "git rebase -x \"a; swift test\" main",
            "git grep -O\"cd x; swift test\" a",
            "gh alias set t \"!cd x; swift test\"",
            "echo a # it's\nswift test # it's",
            "echo \"a; swift test\" & cat x",
            "echo \"a; swift test\" > r; rg --hostname-bin bash x r",
            "echo \"a; swift test\" > r; cat --pager \"bash r\" x",
            "echo \"a; swift test\" > r; rg \"--p\\\nre\" bash x r",
            "echo \"a; swift test\" > r; rg --pr{e,x} bash x r",
            "printf -v GIT_EDITOR \"cd x; swift test\"; git commit",
            "echo \"a; swift test\" > r; rg --pre bash x r",
            "echo \"a; swift test\" > r; rg --p\"re\" bash x r",
            "echo \"a; swift test\" | sort --compress-program=bash",
            "echo \"a\nswift test\" >> .git/hooks/pre-commit; git commit",
            "tmux new -d \"cd x; swift test\"",
            "V=\"cd x; swift test\"; tmux new -d \"$V\"",
            "GIT_EDITOR=\"cd x; swift test\" git commit",
            "S=\"bash\"; echo \"cd x; swift test\" | $S",
            "echo \"cd x; swift test\" | ${SHELL:-sh}",
            "echo \"cd x; swift test\" | sudo -s",
            "echo \"a\nswift test\" | while read -r l; do $l; done",
            "echo \"cd x; swift test\" > /tmp/r; chmod +x /tmp/r; /tmp/r",
            "echo \"cd x; swift test\" >& >(sh)",
            "echo \"a; swift test\" & swift test",
        ] {
            #expect(try rewrite(command) != nil, "\(command)")
        }
    }
}
