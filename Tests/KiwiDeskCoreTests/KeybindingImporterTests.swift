import Foundation
import Testing

@testable import KiwiDeskCore

@Suite("LuaBindingBody extraction")
struct LuaBindingBodyTests {
    @Test("Pulls a one-line body out of the whole call")
    func inlineBody() {
        let source =
            "KiwiDesk.bind(\"alt+h\", function() "
            + "KiwiDesk.focus(\"left\") end)"
        #expect(
            // Leading indent and per-line trailing space are both
            // stripped, so the inline form has no dangling space.
            LuaBindingBody.extract(
                from: source,
                firstLine: 1,
                lastLine: 1
            ) == "KiwiDesk.focus(\"left\")"
        )
    }

    @Test("Balances nested if/end and dedents")
    func nestedIf() {
        let source = """
            KiwiDesk.bind("x", function()
              if cond then
                do_thing()
              end
            end)
            """
        #expect(
            LuaBindingBody.extract(
                from: source,
                firstLine: 1,
                lastLine: 5
            ) == "if cond then\n  do_thing()\nend"
        )
    }

    @Test("A for loop's do is closed by its own end")
    func forLoop() {
        let source = """
            bind(function()
              for i = 1, 3 do
                step(i)
              end
            end)
            """
        #expect(
            LuaBindingBody.extract(
                from: source,
                firstLine: 1,
                lastLine: 5
            ) == "for i = 1, 3 do\n  step(i)\nend"
        )
    }

    @Test("`end` inside a string or comment isn't counted")
    func endInTrivia() {
        let source = """
            bind(function()
              local s = "end"  -- end here
              print(s)
            end)
            """
        #expect(
            LuaBindingBody.extract(
                from: source,
                firstLine: 1,
                lastLine: 4
            ) == "local s = \"end\"  -- end here\nprint(s)"
        )
    }

    @Test("An empty body comes back empty, not nil")
    func emptyBody() {
        #expect(
            LuaBindingBody.extract(
                from: "bind(function() end)",
                firstLine: 1,
                lastLine: 1
            ) == ""
        )
    }

    @Test("A range with no function returns nil")
    func noFunction() {
        #expect(
            LuaBindingBody.extract(
                from: "local x = 1",
                firstLine: 1,
                lastLine: 1
            ) == nil
        )
    }
}

@Suite("KeyCombo instance round-trip")
struct KeyComboInstanceTests {
    @Test("comboString() reverses parse for import")
    func roundTrip() throws {
        let combo = try #require(KeyCombo.parse("cmd+shift+left"))
        let text = try #require(combo.comboString())
        #expect(text == "shift+command+left")
        #expect(KeyCombo.parse(text) == combo)
    }
}

/// Minimal registrar so a `KeybindingManager` can accept binds in
/// the importer integration test.
@MainActor
private final class CapturingRegistrar: HotkeyRegistrar {
    private var next: UInt32 = 1
    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        defer { next += 1 }
        return next
    }
    func unregister(id: UInt32) {}
}

@Suite("KeybindingImporter integration", .serialized)
@MainActor
struct KeybindingImporterIntegrationTests {
    @Test("Recovers combos and bodies from a real file")
    func recoversFromFile() throws {
        let dir =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-import-\(UUID())")
        try FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true
        )
        let file = dir.appendingPathComponent("init.lua")
        try """
        KiwiDesk.grab("alt+h", function()
          KiwiDesk.focus("left")
        end)
        """.write(to: file, atomically: true, encoding: .utf8)

        let lua = try #require(LuaInterpreter())
        let manager = KeybindingManager(
            registrar: CapturingRegistrar()
        )
        // Mimic the real `KiwiDesk.bind`: capture the combo and
        // the function ref straight from the loaded file.
        lua.register("grab") { args in
            guard case .string(let comboText) = args.first,
                case .functionRef(let ref) = args.dropFirst().first,
                let combo = KeyCombo.parse(comboText)
            else { return .value(.none) }
            manager.bind(combo, ref: ref)
            return .value(.none)
        }
        try lua.runFile(file).get()

        let layers = KeybindingImporter.layers(
            from: manager,
            interpreter: lua,
            readFile: {
                try? String(contentsOfFile: $0, encoding: .utf8)
            }
        )
        let defaultLayer = try #require(
            layers.first { $0.name == KeyLayer.defaultName }
        )
        let row = try #require(defaultLayer.bindings.first)
        #expect(row.combo == "option+h")
        #expect(row.lua == "KiwiDesk.focus(\"left\")")
        #expect(row.kind == .custom)
    }
}
