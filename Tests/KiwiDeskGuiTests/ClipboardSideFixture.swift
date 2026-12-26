import AppKit

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A history made up in memory and the model over it: no pasteboard,
/// no keychain, no file (#4167).
@MainActor
final class ClipboardSideRig {
    /// Monday 19 January 2026, 15:00 UTC.
    static let now = Date(timeIntervalSince1970: 1_768_834_800)
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    let model: JumpModel
    var reading: ClipboardReading
    var recording = ClipboardRecordingState.recording
    var picked: [(UUID, ClipboardPress)] = []
    var pickAnswer: ClipboardSide.Notice?
    var calls: [String] = []
    var spoken: [String] = []
    var deadKeys = 0
    var closes = 0
    /// Holds each search until `answer` lets it go.
    var holdsSearch = false
    /// A history that closes between a read and its search.
    var losesSearch = false
    /// The same as `holdsSearch` for a delete.
    var holdsDelete = false
    /// What a click's hold reads now, and what each pick was given.
    var hold: TimeInterval = 0
    var holds: [TimeInterval] = []
    var thumbnailAsks: [UUID] = []
    private var held: [CheckedContinuation<Void, Never>] = []
    /// Each search's door for the start of its answer, in order.
    private var onParts: [@MainActor ([ClipboardMatch]) -> Void] = []

    init(_ items: [ClipboardItem]) {
        reading = .items(items)
        model = JumpModel(
            snapshot: JumpStripTests.snapshot,
            icons: [:],
            rowCap: 3,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        model.onDeadKey = { [weak self] in self?.deadKeys += 1 }
        model.onClose = { [weak self] in self?.closes += 1 }
        model.onAnnounce = { [weak self] in self?.spoken.append($0) }
        var doors = ClipboardDoors()
        doors.now = { Self.now }
        // `now` is midnight in Tokyo, which would part its items.
        doors.calendar = { Self.calendar }
        doors.enter = { [weak self] in
            self?.calls.append("enter")
            return ClipboardPasteTarget(pid: 7)
        }
        doors.leave = { [weak self] in self?.calls.append("leave") }
        doors.read = { [weak self] in
            self?.reading ?? .unavailable(.notOpen)
        }
        doors.recording = { [weak self] in self?.recording ?? .off }
        doors.search = { [weak self] query, _, onPart in
            self?.onParts.append(onPart)
            return await self?.find(query)
        }
        doors.clickHold = { [weak self] in self?.hold ?? 0 }
        doors.pick = { [weak self] id, press, hold in
            self?.picked.append((id, press))
            self?.holds.append(hold)
            return self?.pickAnswer
        }
        doors.setFavorite = { [weak self] id, on in
            self?.change(id) { $0.isFavorite = on } ?? false
        }
        doors.isPastLimit = {
            Self.now.timeIntervalSince($0.date) > 30 * 86_400
        }
        doors.delete = { [weak self] in
            await self?.waitToDelete()
            return self?.delete($0) ?? false
        }
        doors.undo = { [weak self] in self?.undo() ?? .failed }
        // As Core's `start` signals it.
        doors.retry = { [weak self] in
            self?.calls.append("retry")
            for state in [ClipboardRecordingState.stopped, .opening] {
                self?.recording = state
                self?.model.clipboardChanged()
            }
        }
        doors.thumbnail = { [weak self] in
            self?.thumbnailAsks.append($0)
            return nil
        }
        model.clipboardDoors = doors
    }

    static func item(
        _ text: String? = "text",
        kind: ClipboardKind = .text,
        ago: TimeInterval = 60,
        favorite: Bool = false,
        app: String? = nil,
        files: [String] = []
    ) -> ClipboardItem {
        ClipboardItem(
            id: UUID(),
            kind: kind,
            date: now.addingTimeInterval(-ago),
            sourceApp: app,
            isFavorite: favorite,
            preview: kind == .text ? text : nil,
            files: files.map { URL(fileURLWithPath: $0) },
            digest: Data(),
            blobs: []
        )
    }

    var side: ClipboardSide? { model.clipboard }
    var rows: [String?] {
        side?.list?.rows.map(\.item.preview) ?? []
    }
    var selected: String? { side?.list?.selected?.item.preview }

    func open() async {
        model.setScope(.clipboard)
        await settle()
    }

    func press(_ key: ClipboardKey, repeated: Bool = false) async {
        model.handle(.clipboard(key), repeated: repeated)
        await settle()
    }

    /// The doors answer at once, so their tasks end in a few turns.
    func settle() async {
        for _ in 0..<40 { await Task.yield() }
    }

    func answer() async {
        holdsSearch = false
        holdsDelete = false
        // The newest first, each to its end, so an old answer is last.
        while let next = held.popLast() {
            next.resume()
            await settle()
        }
    }

    private func waitToDelete() async {
        guard holdsDelete else { return }
        await withCheckedContinuation { held.append($0) }
    }

    var searches: Int { onParts.count }

    /// The first `count` of what `query` finds, ahead of the answer
    /// to that `search`, the last one where none is named.
    func answer(part count: Int, of query: String, search: Int? = nil) {
        let part = Array((matches(of: query) ?? []).prefix(count))
        onParts[search ?? onParts.count - 1](part)
    }

    /// Another app copied `item`.
    func record(_ item: ClipboardItem) async {
        guard case .items(let items) = reading else { return }
        reading = .items([item] + items)
        model.clipboardChanged()
        await settle()
    }

    private func find(_ query: String) async -> [ClipboardMatch]? {
        // As the history was when it was asked.
        let found = losesSearch ? nil : matches(of: query)
        if holdsSearch {
            await withCheckedContinuation { held.append($0) }
        }
        return found
    }

    private func matches(of query: String) -> [ClipboardMatch]? {
        guard case .items(let items) = reading else { return nil }
        return items.compactMap { item in
            guard let text = item.preview,
                let range = text.range(of: query)
            else { return nil }
            return ClipboardMatch(
                id: item.id,
                place: .text,
                text: text,
                range: range
            )
        }
    }

    // MARK: Core's side of an act: the change, then its signal

    private var deleted: (Int, ClipboardItem)?

    private func change(
        _ id: UUID,
        _ change: (inout ClipboardItem) -> Void
    ) -> Bool {
        guard case .items(var items) = reading,
            let index = items.firstIndex(where: { $0.id == id })
        else { return false }
        change(&items[index])
        reading = .items(items)
        model.clipboardChanged()
        return true
    }

    private func delete(_ id: UUID) -> Bool {
        guard case .items(var items) = reading,
            let index = items.firstIndex(where: { $0.id == id })
        else { return false }
        deleted = (index, items.remove(at: index))
        reading = .items(items)
        model.clipboardChanged()
        return true
    }

    private func undo() -> ClipboardUndoOutcome {
        guard case .items(var items) = reading, let (index, item) = deleted
        else { return .nothingToUndo }
        items.insert(item, at: index)
        deleted = nil
        reading = .items(items)
        model.clipboardChanged()
        return .restored(item.id)
    }
}
