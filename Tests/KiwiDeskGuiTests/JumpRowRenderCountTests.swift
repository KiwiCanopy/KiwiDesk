import AppKit
import Combine
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// How many KiwiHub rows one input change re-renders (#4016 ▸
/// V5-16): a row is mounted `.equatable()` on its drawn value
/// (`JumpRowRenderSeamTests`), so the rows whose value changes are
/// the rows whose body runs.
@MainActor
@Suite("KiwiHub rows re-rendered per input change")
struct JumpRowRenderCountTests {
    /// Eleven windows: two in Space 2 that ⌥ can swap here and ⇧
    /// can move here, a third there that floats, which ⇧ moves but ⌥
    /// cannot swap, then eight already here, which neither reaches.
    private static func model() -> JumpModel {
        let entries = (1...11).map { id -> JumpEntry in
            let there = id <= 3
            let block: JumpSwapBlock? = id == 3 ? .floating : nil
            return JumpEntry(
                target: .window(WindowID(UInt32(id))),
                pid: pid_t(id),
                app: "App \(id)",
                title: "",
                space: there ? "2" : "1",
                spaceIcon: nil,
                status: .shown,
                movesHere: there,
                swapBlock: block
            )
        }
        return JumpModel(
            snapshot: JumpSnapshot(
                entries: entries,
                here: "1",
                hereIcon: nil,
                swapsInHere: true
            ),
            icons: [:],
            rowCap: 12,
            pointer: .zero
        )
    }

    /// The rows whose drawn value differs after `change`.
    private static func changed(
        _ model: JumpModel,
        by change: (JumpModel) -> Void
    ) -> Int {
        let before = model.drawnRows()
        change(model)
        let after = model.drawnRows()
        #expect(before.count == after.count)
        return zip(before, after).filter { $0 != $1 }.count
    }

    @Test("the fixture lists eleven rows, the three in Space 2 first")
    func fixture() {
        let model = Self.model()
        #expect(model.list.rowCount == 11)
        #expect(
            model.list.results.prefix(3).allSatisfy {
                $0.entry.space == "2"
            }
        )
    }

    @Test("⌥ re-renders only the rows it can swap here, not one it moves")
    func optionReachesTheSwapRows() {
        let model = Self.model()
        #expect(Self.changed(model) { $0.noteModifiers(.option) } == 2)
        #expect(Self.changed(model) { $0.noteModifiers([]) } == 2)
    }

    @Test("⇧ re-renders only the row it moves")
    func shiftReachesTheActedRow() {
        let model = Self.model()
        #expect(Self.changed(model) { $0.noteModifiers(.shift) } == 1)
    }

    @Test("⌘ re-renders the nine numbered rows")
    func commandReachesTheDigits() {
        let model = Self.model()
        #expect(Self.changed(model) { $0.noteModifiers(.command) } == 9)
        #expect(
            Self.changed(model) {
                $0.noteModifiers([.command, .option])
            } == 9
        )
    }

    @Test("a hover move re-renders the row it leaves and the one it lifts")
    func hoverReachesTwoRows() {
        let model = Self.model()
        #expect(
            Self.changed(model) {
                $0.noteHover(.row(4), pointer: CGPoint(x: 1, y: 1))
            } == 1
        )
        #expect(
            Self.changed(model) {
                $0.noteHover(.row(6), pointer: CGPoint(x: 2, y: 2))
            } == 2
        )
    }

    @Test("a write no row draws re-renders none")
    func unrelatedWriteReachesNone() {
        let model = Self.model()
        #expect(Self.changed(model) { $0.chords = [.view: "⌥V"] } == 0)
    }

    /// The panel observes the model whole, so a write it publishes
    /// re-runs the panel's body; held keys and the pointer's lift
    /// live on `JumpInput` and publish nothing there
    /// (`JumpPanelInputTrackingTests` pins the panel body itself).
    @Test("a held key or a hover move publishes nothing on the model")
    func inputPublishesNothingOnTheModel() {
        let model = Self.model()
        var published = 0
        let watch = model.objectWillChange.sink { published += 1 }
        model.noteModifiers(.option)
        model.noteModifiers([.command, .shift])
        model.noteHover(.row(4), pointer: CGPoint(x: 1, y: 1))
        model.clearHover()
        model.noteModifiers([])
        #expect(published == 0)
        watch.cancel()
    }

    /// An Applications row compares its icon by identity, so the
    /// cache must hand one object per app or every event redraws
    /// every app row.
    @Test("an app row's icon is one object per app")
    func appIconIsStable() {
        let first = AppIconCache.shared.icon(forBundleID: "com.apple.finder")
        let again = AppIconCache.shared.icon(forBundleID: "com.apple.finder")
        let same = first === again
        #expect(same)
    }
}
