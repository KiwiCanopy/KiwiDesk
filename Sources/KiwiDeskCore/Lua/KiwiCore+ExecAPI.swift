import Foundation

/// `KiwiDesk.exec` and the non-blocking `os.execute` bridge
/// (issue #5).
///
/// The Lua VM runs synchronously on the main thread, and the
/// runaway-script guard is an instruction-count hook — a
/// callback blocking inside a C call (`system()`, pipe reads)
/// executes zero VM instructions, so the hook can never fire
/// and the whole app freezes. External commands therefore must
/// always go through `ExecLauncher`, which backgrounds them.
///
/// `exec` is deliberately Lua-only, like `bind` and `on`: its
/// callback cannot cross the JSON socket, and exposing shell
/// execution on the IPC socket would let any client with file
/// access to it run commands under KiwiDesk's identity (and
/// its Accessibility grant). Do not add it to the dispatcher.
extension KiwiCore {
    /// Default `KiwiDesk.exec` timeout when the call gives none
    /// (#467): generous, since hook commands finish in
    /// milliseconds — it bounds only a genuine hang.
    static let defaultExecTimeout: TimeInterval = 30

    func registerExecAPI(on lua: LuaInterpreter) {
        lua.register("exec") { [weak self, weak lua] args in
            let callbackRef: Int32?
            if case .functionRef(let ref) =
                args.dropFirst().first ?? .none
            {
                callbackRef = ref
            } else {
                callbackRef = nil
            }
            // Optional third argument: timeout in seconds. Absent
            // → a generous default so a hung hook child (a wedged
            // sketchybar --trigger, say) can't accumulate without
            // bound (#467); hook commands are ms-scale, so the
            // deadline only bites a genuine hang. An explicit
            // `0` (or negative) means no limit, for a deliberately
            // long-running command.
            let timeout: TimeInterval?
            if case .number(let t) =
                args.dropFirst(2).first ?? .none
            {
                timeout = t > 0 ? t : nil
            } else {
                timeout = Self.defaultExecTimeout
            }
            // Optional fourth argument: dedup (default true). While
            // an identical command is already in flight, skip the
            // spawn — correct for trigger-style pokes and the cap
            // that keeps a wedged receiver from piling up children
            // (#467). Pass `false` for legitimately-parallel
            // identical commands.
            let dedup =
                args.dropFirst(3).first?.boolValue ?? true
            guard let self,
                let command = args.first?.stringValue,
                !command.isEmpty
            else {
                // The trampoline already took registry refs
                // on any function arguments; don't leak them.
                for case .functionRef(let ref) in args {
                    lua?.release(ref: ref)
                }
                return Self.refusal(
                    "exec",
                    "expected a command string",
                    by: self
                )
            }
            var onExit: ExecLauncher.ExitHandler?
            if let ref = callbackRef {
                // Bind the ref to the VM that minted it: on
                // a config reload the weak capture goes nil
                // and the callback drops silently. A ref must
                // never reach a different VM's registry —
                // its slot may already belong to an unrelated
                // function there.
                onExit = {
                    [weak self, weak lua] code, out, err in
                    guard let lua else { return }
                    defer { lua.release(ref: ref) }
                    let result = lua.call(
                        ref: ref,
                        args: [
                            .number(Double(code)),
                            .string(out),
                            .string(err),
                        ]
                    )
                    if case .failure(let error) = result {
                        self?.onLog(
                            "exec callback error: \(error)"
                        )
                    }
                }
            }
            let outcome = self.exec.launch(
                command,
                timeout: timeout,
                dedup: dedup,
                onExit: onExit
            )
            // No child ran, so nothing else releases the callback.
            if let ref = callbackRef {
                switch outcome {
                case .started: break
                case .skipped, .failed: lua?.release(ref: ref)
                }
            }
            switch outcome {
            case .started(let pid):
                return .value(.number(Double(pid)))
            case .skipped:
                return .value(.bool(false))
            case .failed(let message):
                return Self.refusal("exec", message, by: self)
            }
        }
        neutralizeBlockingOSCalls(on: lua)
    }

    /// Rewrites stdlib entry points that either block in C
    /// (where the instruction-count watchdog cannot interrupt
    /// them) or could instantly kill the app:
    ///
    /// - `os.execute` becomes fire-and-forget via `exec`.
    /// - `io.popen` is disabled (its synchronous
    ///   read-the-output contract cannot be honored without
    ///   blocking).
    /// - `os.exit` is stubbed out; calling it from config
    ///   would otherwise terminate the app immediately.
    private func neutralizeBlockingOSCalls(
        on lua: LuaInterpreter
    ) {
        lua.run(
            """
            local launch = KiwiDesk.exec
            local warned = false
            os.execute = function(command)
                if command == nil then return true end
                if not warned then
                    warned = true
                    KiwiDesk.debug_log(
                        "os.execute runs asynchronously in "
                        .. "KiwiDesk; use KiwiDesk.exec(cmd, "
                        .. "callback) for exit codes")
                end
                launch(command)
                return true
            end
            io.popen = function()
                return nil, "io.popen is disabled (it "
                    .. "blocks the app); use KiwiDesk.exec("
                    .. "cmd, callback) instead"
            end
            os.exit = function(code)
                KiwiDesk.debug_log(
                    "os.exit(" .. tostring(code)
                    .. ") is disabled in KiwiDesk config")
            end
            """
        )
    }
}
