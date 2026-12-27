import CLua
import Foundation

public enum LuaError: Error, Equatable {
    case initializationFailed
    /// Syntax or runtime failure, including sandbox timeouts.
    case runtime(String)

}

/// Boxed Swift closure callable from Lua.
private final class FunctionBox {
    let fn: @MainActor ([LuaValue]) -> LuaReturn

    init(_ fn: @escaping @MainActor ([LuaValue]) -> LuaReturn) {
        self.fn = fn
    }
}

/// C trampoline: recovers the box from the closure's upvalue,
/// bridges arguments, and pushes the result: none, one value, or
/// `nil` plus the message of a refusal (#3830). Runs while the VM
/// executes on the main thread.
private func trampoline(_ state: OpaquePointer?) -> Int32 {
    guard let state,
        let pointer = lua_touserdata(
            state,
            shim_lua_upvalueindex(1)
        )
    else { return 0 }
    // The VM only ever runs on the main thread; the box is
    // MainActor-owned in practice.
    nonisolated(unsafe) let box = Unmanaged<FunctionBox>
        .fromOpaque(pointer)
        .takeUnretainedValue()
    var args: [LuaValue] = []
    let argc = lua_gettop(state)
    if argc > 0 {
        for index in 1...argc {
            args.append(LuaBridge.read(state, at: index))
        }
    }
    switch MainActor.assumeIsolated({ box.fn(args) }) {
    case .value(.none):
        return 0
    case .value(let value):
        LuaBridge.push(value, on: state)
        return 1
    case .refused(let message):
        lua_pushnil(state)
        lua_pushstring(state, message)
        return 2
    }
}

/// Embedded Lua 5.5 VM hosting user configuration and scripts.
///
/// Runs on MainActor; execution is bounded by an instruction count hook
/// enforcing `timeout`. Callbacks disable on error (`EventBus`,
/// `KeybindingManager`).
@MainActor
public final class LuaInterpreter {
    /// Budget per VM entry, in seconds.
    public var timeout: TimeInterval = 0.5

    /// Who runs the innermost code, nil while none does.
    private(set) var origin: LuaOrigin?

    private var state: OpaquePointer?
    private var boxes: [FunctionBox] = []

    public init?() {
        guard let created = luaL_newstate() else { return nil }
        shim_luaL_openlibs(created)
        shim_enable_timeout_hook(created, 10_000)
        state = created
    }

    isolated deinit {
        if let state {
            lua_close(state)
        }
    }

    @discardableResult
    public func run(
        _ code: String,
        as origin: LuaOrigin = .callback
    ) -> Result<Void, LuaError> {
        guard let state else {
            return .failure(.initializationFailed)
        }
        guard luaL_loadstring(state, code) == SHIM_LUA_OK
        else {
            return .failure(.runtime(popError(state)))
        }
        return protectedCall(state, argc: 0, as: origin)
    }

    @discardableResult
    public func runFile(
        _ url: URL,
        as origin: LuaOrigin = .callback
    ) -> Result<Void, LuaError> {
        guard let state else {
            return .failure(.initializationFailed)
        }
        guard
            luaL_loadfilex(state, url.path, nil) == SHIM_LUA_OK
        else {
            return .failure(.runtime(popError(state)))
        }
        return protectedCall(state, argc: 0, as: origin)
    }

    /// Compiles `body` as a Lua function and returns a registry
    /// ref. Not discardable: a discarded `.success` orphans a
    /// registry slot — release with `release(ref:)`
    /// (`KeybindingManager.reset()`, `KeybindingManager.fire`).
    public func makeFunction(
        body: String
    ) -> Result<Int32, LuaError> {
        guard let state else {
            return .failure(.initializationFailed)
        }
        guard luaL_loadstring(state, Self.wrapped(body)) == SHIM_LUA_OK
        else {
            return .failure(.runtime(popError(state)))
        }
        // A crafted body can ESCAPE the wrapper
        // (`end, (…)(), function()`) and execute code during this
        // pcall, so it runs under the same watchdog deadline as
        // every other VM entry, and as nobody's act (#4167).
        let outer = origin
        origin = .callback
        defer { origin = outer }
        shim_set_deadline(
            state,
            shim_monotonic_now() + timeout
        )
        defer { shim_set_deadline(state, 0) }
        guard shim_lua_pcall(state, 0, 1, 0) == SHIM_LUA_OK
        else {
            return .failure(.runtime(popError(state)))
        }
        let ref = luaL_ref(state, SHIM_LUA_REGISTRYINDEX)
        return .success(ref)
    }

    /// The interpreter's message where `body` does not compile as
    /// `makeFunction` wraps it, else nil. Compiles only and runs
    /// nothing, so a body escaping the wrapper executes no code
    /// (#2574) — and so cannot see an error that escape raises.
    public func compileError(body: String) -> String? {
        guard let state else { return nil }
        guard luaL_loadstring(state, Self.wrapped(body)) == SHIM_LUA_OK
        else {
            return popError(state)
        }
        shim_lua_pop(state, 1)
        return nil
    }

    /// A binding body as one chunk returning its function — the one
    /// shape `makeFunction` and `compileError` both load.
    private static func wrapped(_ body: String) -> String {
        "return function()\n\(body)\nend"
    }

    /// Calls a Lua function previously captured as a registry reference
    /// (`LuaValue.functionRef`).
    @discardableResult
    public func call(
        ref: Int32,
        args: [LuaValue] = [],
        as origin: LuaOrigin = .callback
    ) -> Result<Void, LuaError> {
        guard let state else {
            return .failure(.initializationFailed)
        }
        lua_rawgeti(
            state,
            SHIM_LUA_REGISTRYINDEX,
            lua_Integer(ref)
        )
        guard shim_lua_isfunction(state, -1) != 0 else {
            shim_lua_pop(state, 1)
            return .failure(.runtime("stale function ref"))
        }
        for arg in args {
            LuaBridge.push(arg, on: state)
        }
        return protectedCall(state, argc: Int32(args.count), as: origin)
    }

    /// Releases a captured function reference.
    public func release(ref: Int32) {
        guard let state else { return }
        luaL_unref(state, SHIM_LUA_REGISTRYINDEX, ref)
    }

    /// Returns chunk name and 1-based line range for function ref (#4).
    public func functionSource(
        ref: Int32
    ) -> (source: String, firstLine: Int, lastLine: Int)? {
        guard let state else { return nil }
        var first: Int32 = 0
        var last: Int32 = 0
        guard
            let cString = shim_func_source(
                state,
                ref,
                &first,
                &last
            )
        else { return nil }
        return (String(cString: cString), Int(first), Int(last))
    }

    /// The upvalues of a function ref by name (#2485): a string,
    /// number or boolean as its value, anything else as nil. Runs
    /// no Lua code and mints no ref.
    public func functionUpvalues(ref: Int32) -> [String: LuaValue?] {
        guard let state else { return [:] }
        lua_rawgeti(state, SHIM_LUA_REGISTRYINDEX, lua_Integer(ref))
        defer { shim_lua_pop(state, 1) }
        guard shim_lua_isfunction(state, -1) != 0 else { return [:] }
        var values: [String: LuaValue?] = [:]
        var n: Int32 = 1
        while let name = lua_getupvalue(state, -1, n) {
            values[String(cString: name)] = Self.scalar(state, at: -1)
            shim_lua_pop(state, 1)
            n += 1
        }
        return values
    }

    /// A value only where its literal is exact: nil for a string
    /// with a NUL or invalid UTF-8, an integer from 2^53 on and an
    /// integral float, whose spelling would read as an integer.
    private static func scalar(
        _ state: OpaquePointer,
        at index: Int32
    ) -> LuaValue? {
        switch lua_type(state, index) {
        case SHIM_LUA_TBOOLEAN:
            return .bool(lua_toboolean(state, index) != 0)
        case SHIM_LUA_TNUMBER where lua_isinteger(state, index) != 0:
            let n = shim_lua_tointeger(state, index)
            return n.magnitude < 1 << 53 ? .number(Double(n)) : nil
        case SHIM_LUA_TNUMBER:
            let n = shim_lua_tonumber(state, index)
            return n == n.rounded() ? nil : .number(n)
        case SHIM_LUA_TSTRING:
            var length = 0
            guard let bytes = lua_tolstring(state, index, &length)
            else { return nil }
            let data = Data(bytes: bytes, count: length)
            let text = String(decoding: data, as: UTF8.self)
            guard !data.contains(0), Data(text.utf8) == data
            else { return nil }
            return .string(text)
        default:
            return nil
        }
    }

    // MARK: - Registration

    /// Exposes a Swift closure as `tableName.name(...)`. The
    /// global table is created on first use.
    public func register(
        _ name: String,
        in tableName: String = "KiwiDesk",
        _ fn: @escaping @MainActor ([LuaValue]) -> LuaReturn
    ) {
        guard let state else { return }
        ensureGlobalTable(tableName)
        let box = FunctionBox(fn)
        boxes.append(box)
        lua_pushlightuserdata(
            state,
            Unmanaged.passUnretained(box).toOpaque()
        )
        lua_pushcclosure(state, trampoline, 1)
        lua_setfield(state, -2, name)
        shim_lua_pop(state, 1)
    }

    /// Reads a global variable.
    public func global(_ name: String) -> LuaValue {
        guard let state else { return .none }
        lua_getglobal(state, name)
        defer { shim_lua_pop(state, 1) }
        return LuaBridge.read(state, at: -1)
    }

    // MARK: - Internals

    private func ensureGlobalTable(_ name: String) {
        guard let state else { return }
        lua_getglobal(state, name)
        if shim_lua_istable(state, -1) == 0 {
            shim_lua_pop(state, 1)
            shim_lua_newtable(state)
            lua_pushvalue(state, -1)
            lua_setglobal(state, name)
        }
    }

    private func protectedCall(
        _ state: OpaquePointer,
        argc: Int32,
        as origin: LuaOrigin
    ) -> Result<Void, LuaError> {
        let outer = self.origin
        self.origin = origin
        defer { self.origin = outer }
        shim_set_deadline(
            state,
            shim_monotonic_now() + timeout
        )
        defer { shim_set_deadline(state, 0) }
        guard shim_lua_pcall(state, argc, 0, 0) == SHIM_LUA_OK
        else {
            return .failure(.runtime(popError(state)))
        }
        return .success(())
    }

    private func popError(_ state: OpaquePointer) -> String {
        defer { shim_lua_pop(state, 1) }
        guard let message = shim_lua_tostring(state, -1) else {
            return "unknown Lua error"
        }
        return String(cString: message)
    }
}
