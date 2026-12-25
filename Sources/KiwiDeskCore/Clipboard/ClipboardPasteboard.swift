import AppKit
import UniformTypeIdentifiers

/// The pasteboard the recorder watches (#4167): the user's, or a
/// test's own named one. The one file that touches a pasteboard in
/// Core (`ClipboardCaptureSeamTests`).
struct ClipboardPasteboard: Sendable {
    let name: NSPasteboard.Name

    static let general = Self(name: .general)

    private var board: NSPasteboard { NSPasteboard(name: name) }

    var changeCount: Int { board.changeCount }

    /// Whether macOS refuses every read (System Settings ▸ Privacy).
    var deniesReads: Bool {
        guard #available(macOS 15.4, *) else { return false }
        return board.accessBehavior == .alwaysDeny
    }

    enum Reading: Sendable {
        /// `isRemote` where it was copied on another device, so no app
        /// on this Mac made it.
        case copy(ClipboardCopy.Content, isRemote: Bool)
        /// Marked, larger than the limit, or of no kind kept.
        case skipped
        /// The pasteboard moved on, so what was read may mix two
        /// copies.
        case changed
        /// Cleared, with nothing added yet.
        case empty
        /// macOS or the app that copied handed nothing over.
        case unreadable
    }

    /// Reads the copy at `count`. Blocks on the app that copied,
    /// which may make its data only now, so it runs off the main
    /// actor through `BlockingCall`. The markers are judged on the
    /// very items read, between two looks at the count; a remote copy
    /// is told by its types alone, before its data is asked for, since
    /// that may fetch it from the other device.
    func read(at count: Int, limit: Int?, takingRemote: Bool) -> Reading {
        let board = board
        guard board.changeCount == count else { return .changed }
        // An item renames an old-style type, so the board's list is
        // read beside the items' own.
        let types = (board.types ?? []).map(\.rawValue)
        guard !types.isEmpty else { return .empty }
        let isRemote = ClipboardSkipRules.isRemote(types)
        guard !ClipboardSkipRules.isMarked(types), takingRemote || !isRemote
        else { return .skipped }
        guard let items = board.pasteboardItems else { return .unreadable }
        let itemTypes = items.flatMap { $0.types.map(\.rawValue) }
        guard !ClipboardSkipRules.isMarked(itemTypes) else { return .skipped }
        let found = Self.content(
            of: items,
            limit: limit,
            isRemote: isRemote
        )
        guard board.changeCount == count else { return .changed }
        // A marker may arrive after the data, which moves no count.
        let after = (board.types ?? []).map(\.rawValue)
        return ClipboardSkipRules.isMarked(after) ? .skipped : found
    }

    /// Files first, then text, then an image: an app that copies
    /// text or a file often adds a picture of it.
    private static func content(
        of items: [NSPasteboardItem],
        limit: Int?,
        isRemote: Bool
    ) -> Reading {
        if items.contains(where: { $0.types.contains(.fileURL) }) {
            let files = items.compactMap(fileURL)
            return files.isEmpty
                ? .unreadable : .copy(.files(files), isRemote: isRemote)
        }
        var unreadable = false
        if items.contains(where: { $0.types.contains(.string) }) {
            let texts = items.compactMap { $0.string(forType: .string) }
            let text = texts.joined(separator: "\n")
            if !text.isEmpty {
                return fits(text.utf8.count, limit)
                    ? .copy(.text(text), isRemote: isRemote) : .skipped
            }
            unreadable = texts.isEmpty
        }
        for item in items {
            for type in ClipboardImage.ranked(item.types.map(\.rawValue)) {
                guard let data = item.data(forType: .init(type)) else {
                    unreadable = true
                    continue
                }
                guard
                    case .image(let kept, let keptType, let preview)? =
                        ClipboardImage.content(data, type: type)
                else { continue }
                // As kept: a TIFF is often ten times its PNG.
                return fits(kept.count, limit)
                    ? .copy(
                        .image(kept, type: keptType, preview: preview),
                        isRemote: isRemote
                    )
                    : .skipped
            }
        }
        return unreadable ? .unreadable : .skipped
    }

    private static func fits(_ bytes: Int, _ limit: Int?) -> Bool {
        limit.map { bytes <= $0 } ?? true
    }

    /// The file an item names, by path: Finder's own reference URL
    /// means nothing after a restart. nil where it names none.
    private static func fileURL(_ item: NSPasteboardItem) -> URL? {
        guard let text = item.string(forType: .fileURL),
            let url = URL(string: text), url.isFileURL
        else { return nil }
        return (url as NSURL).filePathURL
    }

    /// Puts `content` on the pasteboard and answers the change count
    /// it left, a failed write included; a later write by another
    /// app counts past it.
    func write(
        _ content: ClipboardCopy.Content
    ) -> (count: Int, wrote: Bool) {
        let board = board
        let count = board.clearContents()
        let wrote: Bool
        switch content {
        case .text(let text):
            wrote = board.setString(text, forType: .string)
        case .image(let data, let type, _):
            wrote = board.setData(data, forType: .init(type))
        case .files(let urls):
            wrote = board.writeObjects(urls.map { $0 as NSURL })
        }
        return (count, wrote)
    }
}
