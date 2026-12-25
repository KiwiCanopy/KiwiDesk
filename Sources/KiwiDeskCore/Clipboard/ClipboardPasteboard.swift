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
        /// Marked, larger than the limit, or of no kind kept;
        /// formatting alone, without a text, is none.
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
    /// actor through `BlockingCall`. The markers, and the type of a
    /// copy from another device, are judged on the very items read,
    /// between two looks at the count, and before any data is asked
    /// for, since that may fetch it from the other device.
    func read(at count: Int, limit: Int?, takingRemote: Bool) -> Reading {
        let board = board
        var isRemote = false
        func refuses(_ types: [String]) -> Bool {
            isRemote = isRemote || ClipboardSkipRules.isRemote(types)
            return ClipboardSkipRules.isMarked(types)
                || isRemote && !takingRemote
        }
        guard board.changeCount == count else { return .changed }
        // An item renames an old-style type, so the board's list is
        // read beside the items' own.
        let types = (board.types ?? []).map(\.rawValue)
        guard !types.isEmpty else { return .empty }
        guard !refuses(types) else { return .skipped }
        guard let items = board.pasteboardItems else { return .unreadable }
        guard !refuses(items.flatMap { $0.types.map(\.rawValue) })
        else { return .skipped }
        let found = Self.content(of: items, limit: limit)
        guard board.changeCount == count else { return .changed }
        // A marker may arrive after the data, which moves no count.
        guard !refuses((board.types ?? []).map(\.rawValue))
        else { return .skipped }
        switch found {
        case .content(let content): return .copy(content, isRemote: isRemote)
        case .skipped: return .skipped
        case .unreadable: return .unreadable
        }
    }

    private enum Found {
        case content(ClipboardCopy.Content)
        case skipped
        case unreadable
    }

    /// Files first, then text, then an image: an app that copies
    /// text or a file often adds a picture of it.
    private static func content(
        of items: [NSPasteboardItem],
        limit: Int?
    ) -> Found {
        if items.contains(where: { $0.types.contains(.fileURL) }) {
            let files = items.compactMap(fileURL)
            return files.isEmpty
                ? .unreadable : .content(.files(files))
        }
        var unreadable = false
        let offers = items.filter { $0.types.contains(.string) }
        if !offers.isEmpty {
            let texts = offers.compactMap { $0.string(forType: .string) }
            let text = texts.joined(separator: "\n")
            if !text.isEmpty {
                let size = text.utf8.count
                guard fits(size, limit) else { return .skipped }
                // Joined texts have no one formatting.
                let formatting =
                    offers.count == 1
                    ? Self.formatting(
                        of: offers[0],
                        limit: limit.map { $0 - size }
                    ) : []
                return .content(.text(text, formatting: formatting))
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
                    ? .content(.image(kept, type: keptType, preview: preview))
                    : .skipped
            }
        }
        return unreadable ? .unreadable : .skipped
    }

    /// The formatting handed over and no larger than `limit` in all.
    /// What is missing or too large never costs the text.
    private static func formatting(
        of item: NSPasteboardItem,
        limit: Int?
    ) -> [ClipboardFormatting] {
        var size = 0
        return ClipboardCopy.formattingTypes.compactMap { type in
            let name = NSPasteboard.PasteboardType(type)
            guard item.types.contains(name),
                let data = item.data(forType: name), !data.isEmpty,
                fits(size + data.count, limit)
            else { return nil }
            size += data.count
            return ClipboardFormatting(type: type, data: data)
        }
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
        case .text(let text, let formatting):
            // One item, handed over whole: data added later moves no
            // count, so a reader could take the text without it.
            let item = NSPasteboardItem()
            for part in formatting {
                item.setData(part.data, forType: .init(part.type))
            }
            item.setString(text, forType: .string)
            wrote = board.writeObjects([item])
        case .image(let data, let type, _):
            wrote = board.setData(data, forType: .init(type))
        case .files(let urls):
            wrote = board.writeObjects(urls.map { $0 as NSURL })
        }
        return (count, wrote)
    }
}
