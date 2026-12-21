import Foundation
import Testing

@testable import KiwiDeskCore

/// `reset_all_settings` and `discard_saved_arrangement` (#4186):
/// each drives `execute`, the CLI's and the socket's door, so a
/// verb the dispatcher did not recognise answers a refusal here and
/// changes nothing. What each reset clears is
/// `ResetEscapeHatchTests`'; this suite holds the doors to it.
@Suite("Reset verbs", .serialized)
@MainActor
struct ResetCommandTests {
    private func makeCore() -> KiwiCore {
        let dir =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-reset-cmd-\(UUID().uuidString)")
        let core = makeTestCore(configDirectory: dir)
        core.onLog = { _ in }
        return core
    }

    @Test("reset_all_settings resets through the sync Trash")
    func resetThroughTheVerb() throws {
        let core = makeCore()
        try core.guiConfigStore.save(GuiConfig())
        core.tiler.settings.gapsGlobal.outer.top = 42
        var trashed: [URL] = []
        core.sync.trash = {
            trashed.append($0)
            try FileManager.default.removeItem(at: $0)
        }
        var reloads = 0
        core.onSetupReplaced = { reloads += 1 }

        let reply = core.execute(KiwiCore.resetAllSettingsCommand)

        #expect(reply.isSuccess)
        #expect(
            core.tiler.settings.gapsGlobal.outer.top
                == TilingSettings().gapsGlobal.outer.top
        )
        #expect(trashed.contains(core.guiConfigStore.url))
        #expect(reloads == 1)
    }

    /// Core owns the switch, so the Settings button and the verb
    /// both stop following (#4186 ▸ Ruling 2).
    @Test("a reset stores the follow switch off")
    func resetStoresFollowOff() {
        let core = makeCore()
        var stored: [Bool] = []
        core.sync.storeFollows = { stored.append($0) }

        core.resetAllSettings(trash: {
            try FileManager.default.removeItem(at: $0)
        })
        #expect(stored == [false])

        stored = []
        core.execute(KiwiCore.resetAllSettingsCommand)
        #expect(stored == [false])
    }

    @Test("discard_saved_arrangement forgets the remembered Spaces")
    func discardThroughTheVerb() {
        let core = makeCore()
        core.state.remember(WindowID(9), in: SpaceID("gone"))
        #expect(core.state.rememberedSpace(of: WindowID(9)) != nil)

        let reply = core.execute(KiwiCore.discardSavedArrangementCommand)

        #expect(reply.isSuccess)
        #expect(core.state.rememberedSpace(of: WindowID(9)) == nil)
    }
}
