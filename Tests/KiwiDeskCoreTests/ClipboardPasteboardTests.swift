import AppKit
import ImageIO
import Testing
import UniformTypeIdentifiers

@testable import KiwiDeskCore

/// What a capture takes from a pasteboard, over one of the test's
/// own (#4167): never the general one, which is the developer's.
@Suite("Clipboard pasteboard (#4167)")
struct ClipboardPasteboardTests {
    private let subject = ClipboardPasteboard(
        name: NSPasteboard.Name("kiwi-test-\(UUID().uuidString)")
    )
    private var board: NSPasteboard { NSPasteboard(name: subject.name) }

    private func put(_ items: [[NSPasteboard.PasteboardType: Data]]) {
        board.clearContents()
        board.writeObjects(
            items.map { parts in
                let item = NSPasteboardItem()
                for (type, data) in parts { item.setData(data, forType: type) }
                return item
            }
        )
    }

    private func read(
        limit: Int? = nil,
        takingRemote: Bool = true
    ) -> ClipboardPasteboard.Reading {
        subject.read(
            at: subject.changeCount,
            limit: limit,
            takingRemote: takingRemote
        )
    }

    /// A `side`-pixel image, `frames` times over.
    private func image(
        _ type: UTType,
        side: Int = 8,
        frames: Int = 1
    ) throws -> Data {
        let context = try #require(
            CGContext(
                data: nil,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side / 2))
        let picture = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(
                data,
                type.identifier as CFString,
                frames,
                nil
            )
        )
        for _ in 0..<frames {
            CGImageDestinationAddImage(destination, picture, nil)
        }
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func side(_ data: Data) throws -> Int {
        let source = try #require(
            CGImageSourceCreateWithData(data as CFData, nil)
        )
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
            .width
    }

    @Test("Text wins over the picture of it")
    func text() throws {
        put([[.string: Data("kiwi".utf8), .png: try image(.png)]])
        guard case .copy(.text(let text, _), isRemote: false) = read() else {
            Issue.record("no text")
            return
        }
        #expect(text == "kiwi")
    }

    @Test("Files win over their names, and stay locations")
    func files() throws {
        let url = URL(fileURLWithPath: "/clip/a b.pdf")
        put([
            [
                .fileURL: Data(url.absoluteString.utf8),
                .string: Data("a b.pdf".utf8),
            ]
        ])
        guard case .copy(.files(let urls), isRemote: false) = read() else {
            Issue.record("no files")
            return
        }
        #expect(urls == [url])
    }

    @Test("A GIF keeps its bytes, frames included, and gets a preview")
    func gif() throws {
        let gif = try image(.gif, side: 600, frames: 3)
        put([
            [
                .init(UTType.gif.identifier): gif,
                .png: try image(.png), .tiff: try image(.tiff),
            ]
        ])
        guard
            case .copy(.image(let data, let type, let preview), _) = read()
        else {
            Issue.record("no image")
            return
        }
        #expect(data == gif)
        #expect(type == UTType.gif.identifier)
        #expect(try side(#require(preview)) == ClipboardImage.previewSide)
    }

    @Test("An image that does not open gives way to one that does")
    func svg() throws {
        let png = try image(.png)
        let svg = Data("<svg xmlns='http://www.w3.org/2000/svg'/>".utf8)
        put([[.init(UTType.svg.identifier): svg, .png: png]])
        guard case .copy(.image(png, "public.png", _), _) = read() else {
            Issue.record("no image")
            return
        }
    }

    @Test("A marked copy is skipped, whichever item carries the mark")
    func marked() {
        for marker in ClipboardSkipRules.markers {
            let type = NSPasteboard.PasteboardType(marker)
            board.declareTypes([.string, type], owner: nil)
            board.setString("secret", forType: .string)
            board.setData(Data([1]), forType: type)
            guard case .skipped = read() else {
                Issue.record("\(marker) was read")
                continue
            }
        }
        put([
            [.string: Data("a".utf8)],
            [.init("org.nspasteboard.ConcealedType"): Data([1])],
        ])
        guard case .skipped = read() else {
            Issue.record("a second item's mark was missed")
            return
        }
    }

    @Test("A remote copy is told by its type, without its data")
    func remote() {
        let owner = LazyOwner(adding: nil)
        let mark = NSPasteboard.PasteboardType(
            "com.apple.is-remote-clipboard"
        )
        board.declareTypes([.string, mark], owner: owner)
        guard case .skipped = read(takingRemote: false) else {
            Issue.record("a remote copy was read")
            return
        }
        #expect(owner.asked == 0)
        put([[.string: Data("far".utf8), mark: Data([1])]])
        guard case .copy(.text("far", _), isRemote: true) = read() else {
            Issue.record("a remote copy was not taken")
            return
        }
    }

    @Test("A remote mark on an item, or late, is judged as well")
    func remoteAnywhere() {
        let mark = NSPasteboard.PasteboardType(
            "com.apple.is-remote-clipboard"
        )
        for takes in [false, true] {
            put([[.string: Data("a".utf8)], [mark: Data([1])]])
            expectRemote(read(takingRemote: takes), taken: takes)
            board.declareTypes([.string], owner: LazyOwner(adding: mark))
            expectRemote(read(takingRemote: takes), taken: takes)
        }
    }

    private func expectRemote(
        _ reading: ClipboardPasteboard.Reading,
        taken: Bool
    ) {
        switch reading {
        case .copy(_, isRemote: true) where taken: break
        case .skipped where !taken: break
        default: Issue.record("taken \(taken): \(reading)")
        }
    }

    /// The later checks would drop these too, but only after the app
    /// handed over its data.
    @Test("A marked or replaced copy is not asked for its data")
    func notAsked() {
        let owner = LazyOwner(adding: nil)
        // Not a UTI, so only the board lists it, never an item.
        let mark = NSPasteboard.PasteboardType("Pasteboard generator type")
        board.declareTypes([.string, mark], owner: owner)
        guard case .skipped = read() else {
            Issue.record("a marked copy was read")
            return
        }
        #expect(owner.asked == 0)
        board.declareTypes([.string], owner: owner)
        guard
            case .changed = subject.read(
                at: subject.changeCount - 1,
                limit: nil,
                takingRemote: true
            )
        else {
            Issue.record("a later copy was read")
            return
        }
        #expect(owner.asked == 0)
    }

    @Test("A mark added while the data is read still skips the copy")
    func lateMark() {
        let concealed = NSPasteboard.PasteboardType(
            "org.nspasteboard.ConcealedType"
        )
        let owner = LazyOwner(adding: concealed)
        board.declareTypes([.string], owner: owner)
        guard case .skipped = read() else {
            Issue.record("a marked copy was read")
            return
        }
        #expect(owner.asked == 1)
    }

    @Test("The three ruled markers are known")
    func ruledMarkers() {
        for kind in ["Concealed", "Transient", "AutoGenerated"] {
            #expect(
                ClipboardSkipRules.isMarked(["org.nspasteboard.\(kind)Type"])
            )
        }
    }

    @Test("A copy past the limit is skipped, one at it is kept")
    func limit() throws {
        put([[.string: Data("12345".utf8)]])
        guard case .copy = read(limit: 5), case .skipped = read(limit: 4)
        else {
            Issue.record("text limit")
            return
        }
        let png = try image(.png)
        put([[.png: png]])
        guard case .copy = read(limit: png.count),
            case .skipped = read(limit: png.count - 1)
        else {
            Issue.record("image limit")
            return
        }
    }

    @Test("A pasteboard that moved on is not read")
    func movedOn() {
        put([[.string: Data("a".utf8)]])
        let count = subject.changeCount
        put([[.string: Data("b".utf8)]])
        guard
            case .changed = subject.read(
                at: count,
                limit: nil,
                takingRemote: true
            )
        else {
            Issue.record("read a later copy")
            return
        }
    }

    @Test("A type of no kind kept is skipped")
    func otherTypes() {
        put([[.init("com.example.private"): Data([1])]])
        guard case .skipped = read() else {
            Issue.record("not skipped")
            return
        }
    }

    @Test("A write reads back, at the count it answered")
    func write() throws {
        let png = try image(.png)
        let url = URL(fileURLWithPath: "/clip/report.pdf")
        #expect(subject.write(.text("kiwi")) == (subject.changeCount, true))
        #expect(board.string(forType: .string) == "kiwi")
        let count = subject.write(
            .image(png, type: UTType.png.identifier, preview: nil)
        )
        #expect(count == (subject.changeCount, true))
        #expect(board.data(forType: .png) == png)
        #expect(subject.write(.files([url])) == (subject.changeCount, true))
        guard case .copy(.files([url]), _) = read() else {
            Issue.record("no file")
            return
        }
    }
}

/// Promises data, and counts how often it is asked for.
private final class LazyOwner: NSObject {
    private(set) var asked = 0
    private let marker: NSPasteboard.PasteboardType?

    init(adding marker: NSPasteboard.PasteboardType?) {
        self.marker = marker
    }

    @objc func pasteboard(
        _ sender: NSPasteboard,
        provideDataForType type: NSPasteboard.PasteboardType
    ) {
        asked += 1
        sender.setString("far", forType: type)
        if let marker {
            sender.addTypes([marker], owner: nil)
            sender.setData(Data([1]), forType: marker)
        }
    }
}
