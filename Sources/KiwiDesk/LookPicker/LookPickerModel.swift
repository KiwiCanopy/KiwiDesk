import Combine
import KiwiDeskCore
import SwiftUI

/// What a press means in the look picker (#3038).
enum LookPickerKey: Equatable {
    /// ← (-1) or → (+1): the selection only; the desk never moves.
    case step(Int)
    /// ↩: wear the selected look, or close on the worn one.
    case wear
    /// ⌥↩: wear the shipped look with its own wallpaper (#3977).
    case wearWithWallpaper
    /// Esc or ⌘W: close, never undo; ends a rename first.
    case escape
    /// ⌘S: quick-save the Current card (owner ruling Q5).
    case save
    /// ↩ while naming: commit the rename.
    case commitName
}

/// The look picker's state (#3038): the cards, the selection, the
/// worn card, a rename in progress, and how far the wear has come.
/// Its actions are the controller's, handed in as closures.
@MainActor
final class LookPickerModel: ObservableObject {
    enum Phase: Equatable {
        case browsing
        /// ⌥↩ was pressed: the look's wallpaper is being drawn, and a
        /// second press does nothing.
        case drawing
        /// ↩ was pressed: the look is worn under the opaque overlay.
        case wearing
    }

    @Published private(set) var cards: [LookPickerEntry]
    @Published private(set) var selection: Int
    /// The last move wrapped past the row's end, which the row fades
    /// in rather than flies across (ui-designer, 2026-11-26).
    @Published private(set) var wrapped = false
    /// The side the last move went: +1 rightward, -1 leftward.
    @Published private(set) var stepSide = 1
    /// The card the desk wears now, if it is one of the cards.
    @Published private(set) var wornIndex: Int?
    /// The rename field's text while a quick-saved name is open.
    @Published var nameDraft: String?
    @Published private(set) var phase = Phase.browsing
    /// Why the last ⌥↩ wore nothing, until the selection moves.
    @Published private(set) var drawingFailure: String?
    /// The drawing has run past `drawingPatience`: the button dims and
    /// says so. A quick one shows nothing.
    @Published private(set) var drawingShown = false
    private var drawingCue: Task<Void, Never>?
    /// Waits out `drawingPatience`; a test holds it instead.
    var patience: () async -> Void = {
        try? await Task.sleep(for: LookPickerModel.drawingPatience)
    }
    /// The live settings each card paints its look over.
    @Published var settings: TilingSettings {
        didSet {
            measureShades()
            prepareGrounds()
        }
    }
    let spaceLabels: [SpaceGlyph]
    /// The focused Space's place among `spaceLabels`, which each
    /// card's Space Bar marks; -1 marks none.
    let activeSpace: Int
    /// Each card's desk, by index, taken when the picker opened and
    /// again only when the settings change under it (#3719); a
    /// rename keeps its card's.
    @Published var desks: [LookCardDesk?]
    /// Each card's shelf, the live bars wearing its look (#3777),
    /// taken with its desk.
    @Published var shelves: [LookCardShelfView?] = []
    /// Each card's rings, the live focus rings wearing its look.
    @Published var rings: [LookCardRingsView?] = []
    /// Each card's picture, decoded once (#3478).
    let pictures: LookPickerPictures
    /// The smooth backdrops near the selection (#3965).
    let grounds: LookPickerGrounds

    var onWear: (LookPickerEntry) -> Void = { _ in }
    /// Draws a shipped look's own wallpaper, then calls `wearDrawn` or
    /// `failDrawing`.
    var onWearWithWallpaper: (LookPickerEntry) -> Void = { _ in }
    var onClose: () -> Void = {}
    /// Saves the worn look under its quick name; nil where refused.
    var onQuickSave: () -> ShelfLook? = { nil }
    /// Renames a saved look; the stored name, or nil where refused.
    var onRename: (_ from: String, _ to: String) -> String? = { _, _ in
        nil
    }
    var onDeadKey: () -> Void = {}
    var onAnnounce: (String) -> Void = { _ in }

    init(
        cards: [LookPickerEntry],
        worn: Int?,
        settings: TilingSettings,
        spaceLabels: [SpaceGlyph],
        activeSpace: Int = -1,
        desks: [LookCardDesk?] = [],
        pictures: LookPickerPictures = .none,
        grounds: LookPickerGrounds = LookPickerGrounds(draw: nil)
    ) {
        self.cards = cards
        self.wornIndex = worn
        self.selection = worn ?? 0
        self.settings = settings
        self.spaceLabels = spaceLabels
        self.activeSpace = activeSpace
        self.desks = desks
        self.pictures = pictures
        self.grounds = grounds
        pictures.prepare(cards, over: settings)
        measureShades()
        prepareGrounds()
    }

    /// The selected card's first, then outward by place in the row. A
    /// decoded wallpaper brings its own shade; until then, or where it
    /// cannot be read, the card's ground shows.
    private func measureShades() {
        let near = cards.indices.sorted {
            abs($0 - selection) < abs($1 - selection)
        }
        .map { cards[$0] }
        .filter { pictures.picture(of: $0, over: settings) == nil }
        grounds.measure(near, over: settings)
    }

    /// The selected card's backdrop, then the next and the one before,
    /// round the ends; a card showing a wallpaper needs none.
    private func prepareGrounds(leaving: LookPickerEntry? = nil) {
        let count = cards.count
        guard count > 0 else { return }
        var seen: Set<Int> = []
        let near = [selection, selection + 1, selection - 1]
            .map { ($0 + count) % count }
            .filter { seen.insert($0).inserted }
            .map { cards[$0] }
            .filter { !pictures.shows($0, over: settings) }
        grounds.prepare(near, leaving: leaving, over: settings)
    }

    var selected: LookPickerEntry? {
        cards.indices.contains(selection) ? cards[selection] : nil
    }

    var isNaming: Bool { nameDraft != nil }

    /// Card `index`'s desk, nil where none was taken.
    func desk(_ index: Int) -> LookCardDesk? {
        desks.indices.contains(index) ? desks[index] : nil
    }

    func shelf(_ index: Int) -> LookCardShelfView? {
        shelves.indices.contains(index) ? shelves[index] : nil
    }

    func rings(_ index: Int) -> LookCardRingsView? {
        rings.indices.contains(index) ? rings[index] : nil
    }

    /// `repeated` is the key held down: a step wraps on a fresh
    /// press only (#2897).
    func handle(_ key: LookPickerKey, repeated: Bool) {
        // Esc always closes, a wear waiting on the desk or a drawing
        // included.
        if phase != .browsing, key == .escape { return onClose() }
        guard phase == .browsing else { return }
        switch key {
        case .step(let delta):
            guard !isNaming else { return }
            let next = JumpList.stepped(
                selection,
                by: delta,
                count: cards.count,
                wrap: !repeated
            )
            select(
                next,
                side: delta.signum(),
                wrapping: delta > 0 ? next < selection : next > selection
            )
        case .wear:
            guard !isNaming else { return commitName() }
            wearSelected()
        case .wearWithWallpaper:
            wearWithWallpaper()
        case .commitName:
            commitName()
        case .escape:
            if isNaming { nameDraft = nil } else { onClose() }
        case .save:
            quickSave()
        }
    }

    /// A stripe's click: selects that card, wears nothing.
    func select(_ index: Int, side: Int? = nil, wrapping: Bool = false) {
        guard cards.indices.contains(index), !isNaming,
            phase == .browsing
        else { return }
        let moved = index != selection
        let leaving = selected
        drawingFailure = nil
        wrapped = wrapping
        stepSide = side ?? (index < selection ? -1 : 1)
        selection = index
        if moved { prepareGrounds(leaving: leaving) }
        if moved, let spoken = spokenSelection { onAnnounce(spoken) }
    }

    /// ↩ or a click on the card: wear it, or close on the worn one.
    func wearSelected() {
        guard phase == .browsing, let entry = selected else { return }
        guard selection != wornIndex else { return onClose() }
        phase = .wearing
        // Nothing may redraw under the falling drop (#3700).
        grounds.stop()
        onWear(entry)
    }

    /// ⌥↩ or its button: the shipped look with its own wallpaper, drawn
    /// afresh, on a worn card too, where it sets the picture again.
    func wearWithWallpaper() {
        // A press while it draws does nothing, beep included.
        guard phase != .drawing else { return }
        guard phase == .browsing, !isNaming, let entry = selected,
            entry.ownWallpaper != nil
        else { return onDeadKey() }
        phase = .drawing
        drawingFailure = nil
        drawingCue = Task { @MainActor [weak self] in
            await self?.patience()
            guard !Task.isCancelled, let self, phase == .drawing else {
                return
            }
            drawingShown = true
            onAnnounce(LookWallpaperDrawingCue.label)
        }
        onWearWithWallpaper(entry)
    }

    /// The drawing is done: `look` carries it, worn as ↩ wears a look.
    func wearDrawn(_ look: ShelfLook) {
        guard phase == .drawing else { return }
        endDrawing()
        phase = .wearing
        grounds.stop()
        onWear(LookPickerEntry(look: look, kind: .bundled))
    }

    /// Nothing was drawn, and nothing changed.
    func failDrawing(_ reason: String) {
        guard phase == .drawing else { return }
        endDrawing()
        phase = .browsing
        drawingFailure = reason
        onDeadKey()
        onAnnounce(reason)
    }

    private func endDrawing() {
        drawingCue?.cancel()
        drawingCue = nil
        drawingShown = false
    }

    /// How long a drawing runs before the button says so (#3977 ▸
    /// Ruling 2026-12-18).
    static let drawingPatience = Duration.milliseconds(400)

    private func quickSave() {
        guard !isNaming, selected?.kind == .current,
            let saved = onQuickSave()
        else { return onDeadKey() }
        cards[selection] = LookPickerEntry(look: saved, kind: .saved)
        // A saved copy leaves the wallpaper behind.
        measureShades()
        prepareGrounds()
        nameDraft = saved.name
        onAnnounce(LookPickerText.savedAs(saved.name))
    }

    private func commitName() {
        guard let draft = nameDraft, let entry = selected else { return }
        let typed = LibraryNameVerdict.normalized(draft)
        guard typed != entry.look.name else {
            nameDraft = nil
            return
        }
        guard let stored = onRename(entry.look.name, typed) else {
            return onDeadKey()
        }
        var renamed = entry.look
        renamed.name = stored
        cards[selection] = LookPickerEntry(look: renamed, kind: .saved)
        nameDraft = nil
        onAnnounce(LookPickerText.savedAs(stored))
    }

    /// What VoiceOver hears for the selection: name, line, n of m.
    var spokenSelection: String? {
        selected.map {
            LookPickerText.spoken(
                $0,
                worn: selection == wornIndex,
                position: selection + 1,
                count: cards.count
            )
        }
    }
}
