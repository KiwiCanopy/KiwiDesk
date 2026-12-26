import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The KiwiHub page over a real history in a scratch folder (#4167):
/// what it asks, what it does at once and what a refusal leaves.
@Suite("Clipboard history page (#4167)")
@MainActor
struct ClipboardHistoryPageTests {
    private let hour: TimeInterval = 3_600

    /// A model whose history opens. `now` is `pinClipboard`'s.
    private func makeModel() -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        core.clipboard.store = ClipboardStore(
            vault: core.clipboardVault,
            keys: PageKeys(),
            device: { "MAC-A" }
        )
        core.clipboard.isLive = true
        let model = makeTestModel(core: core)
        model.guiManaged = true
        return model
    }

    /// A history that is on, one item per age in hours; the first
    /// `favorites` of them are favorites.
    private func recording(
        _ ages: [Double],
        favorites: Int = 0
    ) async throws -> SettingsModel {
        let model = makeModel()
        var stored = ClipboardSettings()
        stored.isEnabled = true
        try model.core.clipboard.write(stored)
        await model.core.clipboard.resume()
        #expect(model.core.clipboardRecording == .recording)
        let now = model.core.clipboard.machine.now()
        for (index, age) in ages.enumerated() {
            _ = try await model.core.clipboard.store.record(
                ClipboardCopy(
                    .text("item \(index)"),
                    date: now.addingTimeInterval(-age * hour),
                    sourceApp: nil
                ),
                settings: stored
            )
        }
        let items = try await model.core.clipboard.store.items
        #expect(items.count == ages.count)
        for item in items.sorted(by: { $0.date > $1.date }).prefix(favorites) {
            _ = await model.core.setClipboardFavorite(item.id, true)
        }
        return model
    }

    /// Puts a store in that was never opened.
    private func shut(_ model: SettingsModel) {
        model.core.clipboard.store = ClipboardStore(
            vault: model.core.clipboardVault,
            keys: PageKeys(),
            device: { "MAC-A" }
        )
    }

    private func file(_ model: SettingsModel) -> ClipboardSettings? {
        guard case .loaded(let found) = model.core.clipboard.file.read()
        else { return nil }
        return found
    }

    @Test("on is at once, and never reaches gui.json")
    func turnOn() {
        let model = makeModel()
        let sides = model.appWide.kiwiHubSides
        model.setKiwiHubSide(.clipboard, on: true)
        #expect(model.core.isClipboardOn)
        #expect(file(model)?.isEnabled == true)
        #expect(model.appWide.kiwiHubSides == sides)
        #expect(model.clipboard.question == nil)
    }

    @Test("the switch works where init.lua owns the config")
    func luaOwned() {
        let model = makeModel()
        model.guiManaged = false
        model.setKiwiHubSide(.clipboard, on: true)
        #expect(model.core.isClipboardOn)
        model.stepKiwiHubSide(.clipboard, by: -1)
        #expect(model.appWide.kiwiHubSides.ordered.last == .clipboard)
    }

    @Test("off asks first, and Cancel changes nothing")
    func turnOffAsks() async throws {
        let model = try await recording([1, 2, 3], favorites: 1)
        await model.switchClipboard(on: false)?.value
        guard
            case .turnOff(let held?, let favorites) =
                model.clipboard.question
        else {
            Issue.record("no question")
            return
        }
        #expect(held.count == 3)
        #expect(favorites == 1)
        #expect(model.core.isClipboardOn)
        model.clipboard.question = nil
        #expect(model.core.isClipboardOn)
        #expect(file(model)?.isEnabled == true)
        #expect(try await model.core.clipboard.store.items.count == 3)
    }

    @Test("the yes turns it off and deletes")
    func turnOff() async throws {
        let model = try await recording([1])
        await model.switchClipboard(on: false)?.value
        model.answerClipboard(try #require(model.clipboard.question))
        #expect(model.clipboard.question == nil)
        #expect(!model.core.isClipboardOn)
        #expect(file(model)?.isEnabled == false)
        #expect(model.clipboard.failure == nil)
    }

    @Test("a stricter value waits for the yes only where items would go")
    func changeAsks() async throws {
        let model = try await recording([1, 48])
        // Nothing is older than a month.
        await model.pickClipboard(.removeAfter(.year))?.value
        #expect(file(model)?.removeAfter == .year)
        await model.pickClipboard(.removeAfter(.month))?.value
        #expect(model.clipboard.question == nil)
        #expect(file(model)?.removeAfter == .month)
        await model.pickClipboard(.removeAfter(.day))?.value
        guard
            case .change(.removeAfter(.day), let going?, _) =
                model.clipboard.question
        else {
            Issue.record("no question")
            return
        }
        #expect(going.count == 1)
        // The menu keeps the old value while it asks.
        #expect(model.core.clipboardSettings.removeAfter == .month)
        #expect(file(model)?.removeAfter == .month)
        model.answerClipboard(try #require(model.clipboard.question))
        #expect(file(model)?.removeAfter == .day)
    }

    @Test("a history that cannot be read is asked about too")
    func changeUnreadable() async throws {
        let model = try await recording([1])
        shut(model)
        await model.pickClipboard(.historyLimit(250))?.value
        #expect(
            model.clipboard.question
                == .change(
                    .historyLimit(250),
                    going: nil,
                    favoritesFill: false
                )
        )
        #expect(file(model)?.historyLimit == 1_000)
    }

    @Test("a history off meanwhile takes its question along")
    func offElsewhere() async throws {
        let model = try await recording([48])
        await model.pickClipboard(.removeAfter(.hour))?.value
        #expect(model.clipboard.question != nil)
        _ = try await model.core.turnOffClipboard().value
        await model.refreshClipboard().value
        #expect(model.clipboard.question == nil)
    }

    @Test("what cannot be stored says so and changes nothing")
    func refused() async throws {
        let model = try await recording([1])
        try Data("{".utf8).write(to: model.core.clipboard.file.url)
        model.pickClipboard(.skipLargerThan(10))
        #expect(model.clipboard.failure == .change)
        #expect(model.core.clipboardSettings.skipLargerThan == 50)
        await model.refreshClipboard().value
        #expect(model.clipboard.problem == .unreadable)
        model.saveClipboardSettingsAgain()
        #expect(model.clipboard.failure == nil)
        #expect(model.clipboard.problem == nil)
        #expect(file(model)?.skipLargerThan == 50)
    }

    /// The defaults could delete what a longer time kept, and Try
    /// Again opens nothing before KiwiDesk manages windows.
    @Test("settings never read are not saved without the question")
    func neverRead() async throws {
        let model = try await recording([48])
        let core = model.core
        core.clipboard.shutDown()
        let damaged = Data("{".utf8)
        try damaged.write(to: core.clipboard.file.url)
        core.clipboard.knowsStored = false
        core.clipboard.stored = ClipboardSettings()
        core.clipboard.adoptStored()
        #expect(core.clipboardRecording == .stopped)
        #expect(!core.knowsClipboardSettings)
        model.saveClipboardSettingsAgain()
        #expect(try Data(contentsOf: core.clipboard.file.url) == damaged)
        guard case .defaults = model.clipboard.question else {
            Issue.record("no question")
            return
        }
    }

    @Test("a page left behind asks nothing later")
    func leaving() async throws {
        let model = try await recording([48])
        model.showClipboardPage()
        let asking = model.pickClipboard(.removeAfter(.hour))
        model.hideClipboardPage()
        await asking?.value
        #expect(model.clipboard.question == nil)
        #expect(!model.clipboard.isAsking)
        let look = model.clipboard.look
        model.clipboardChanged()
        #expect(model.clipboard.look == look)
        await model.pickClipboard(.removeAfter(.hour))?.value
        #expect(model.clipboard.question != nil)
        // A closed window keeps the page drawn.
        model.showClipboardPage()
        await model.pickClipboard(.removeAfter(.hour))?.value
        model.closeClipboardPage()
        #expect(model.clipboard.question == nil)
        #expect(!model.clipboard.isShown)
        model.reopenClipboardPage()
        #expect(model.clipboard.isShown)
        model.hideClipboardPage()
        model.reopenClipboardPage()
        #expect(!model.clipboard.isShown)
    }

    /// An edit made outside may hold a shorter time: a change goes
    /// over the settings this run knows.
    @Test(
        "a file changed by hand brings nothing along",
        arguments: [
            ClipboardSettingChange.skipLargerThan(10), .historyLimit(250),
        ]
    )
    func fileMoved(change: ClipboardSettingChange) async throws {
        let model = try await recording([1, 48])
        var edited = try #require(file(model))
        edited.removeAfter = .day
        try model.core.clipboard.file.write(edited)
        await model.pickClipboard(change)?.value
        #expect(model.clipboard.question == nil)
        #expect(file(model)?.removeAfter == .week)
        #expect(file(model) == model.core.clipboardSettings)
        #expect(file(model) != ClipboardSettings())
    }

    /// Repaired between the look and the press.
    @Test("saving again over a file that reads changes nothing")
    func readsAgain() async throws {
        let model = try await recording([1])
        model.saveClipboardSettingsAgain()
        #expect(model.clipboard.failure == nil)
        #expect(model.core.clipboardRecording == .recording)
        let whole = try Data(contentsOf: model.core.clipboard.file.url)
        try Data("{".utf8).write(to: model.core.clipboard.file.url)
        await model.core.clipboard.resume()
        #expect(model.core.clipboardRecording == .unavailable)
        try whole.write(to: model.core.clipboard.file.url)
        model.saveClipboardSettingsAgain()
        #expect(model.clipboard.failure == nil)
        // Only Try Again takes up what the file says now.
        #expect(model.core.clipboardRecording == .unavailable)
        #expect(try Data(contentsOf: model.core.clipboard.file.url) == whole)
        model.retryClipboard()
        #expect(
            await pollUntil { model.core.clipboardRecording == .recording }
        )
    }

    @Test("Try Again deletes only what is owed")
    func retryDelete() async throws {
        let model = try await recording([1])
        model.finishClipboardDelete()
        #expect(model.core.isClipboardOn)
        #expect(try await model.core.clipboard.store.items.count == 1)
    }

    @Test("the count covers favorites, and unreadable is not zero")
    func stored() async throws {
        let model = try await recording([1, 2], favorites: 2)
        await model.refreshClipboard().value
        guard case .holds(let tally) = model.clipboard.stored else {
            Issue.record("not counted")
            return
        }
        #expect(tally.count == 2)
        shut(model)
        await model.refreshClipboard().value
        #expect(model.clipboard.stored == .unreadable)
    }

    @Test("the sheet counts and clears one scope")
    func clear() async throws {
        let model = try await recording([0.5, 48], favorites: 1)
        let core = model.core
        let doors = model.clipboardClearDoors
        func count(
            _ range: ClipboardClearRange,
            _ favorites: Bool
        ) async -> ClipboardClearSheet.Count? {
            await ClipboardClearSheet.count(
                range,
                favorites: favorites,
                doors: doors
            )
        }
        let hour = try #require(await count(.lastHour, false))
        #expect(hour.going.count == 0 && hour.onlyFavorites)
        let all = try #require(await count(.all, false))
        #expect(all.going.count == 1 && !all.onlyFavorites)
        #expect(await doors.clear(all.scope, all.favorites))
        #expect(try await core.clipboard.store.items.count == 1)
        #expect(await count(.all, true)?.going.count == 1)
    }
}

/// One key for the test's own store, in memory.
private final class PageKeys: ClipboardKeyStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var secret: Data?

    func read() throws -> Data? { lock.withLock { secret } }
    func create(_ secret: Data) throws -> Data {
        lock.withLock {
            self.secret = secret
            return secret
        }
    }
    func delete() throws { lock.withLock { secret = nil } }
}
