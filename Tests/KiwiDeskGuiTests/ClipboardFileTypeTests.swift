import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Copied files by type (#4640): what a name says, what the chips
/// then let through, and which file names the row.
@Suite("Clipboard file types (#4640)")
@MainActor
struct ClipboardFileTypeTests {
    private func types(_ name: String) -> [ClipboardFileType] {
        let file = URL(
            fileURLWithPath: "/files/" + name,
            isDirectory: name.hasSuffix("/")
        )
        return ClipboardFileType.allCases.filter { $0.holds(file) }
    }

    @Test(
        "a file has one type by its name",
        arguments: [
            (ClipboardFileType.documents, "a.txt a.docx a.doc a.odt a.xlsx"),
            (.documents, "a.key a.pages a.rtfd/ a.pages/ a.ts a.swift a.csv"),
            (.documents, "a.toml a.tsx a.lua a.srt a.eml a.mobi"),
            (.audio, "a.mp3 a.M4A a.wav"),
            (.video, "a.mov a.mp4 a.mkv a.vob"),
            (.archives, "a.zip a.dmg a.tar a.gz a.rar a.zst a.deb"),
            (.folders, "a/ a.b/ v1.2/"),
            (.other, "a a.zzunknown A.app/"),
        ]
    )
    func byName(_ type: ClipboardFileType, _ names: String) {
        for name in names.split(separator: " ") {
            #expect(types(String(name)) == [type], "\(name)")
        }
    }

    @Test("a PDF is a document too")
    func pdf() {
        #expect(types("a.pdf") == [.documents, .pdf])
        #expect(types("a.PDF") == [.documents, .pdf])
        #expect(types("a.pdf/") == [.folders])
        #expect(types("a.ts/") == [.folders])
    }

    @Test("an image is of no type, since Images finds it")
    func images() {
        for name in ["a.png", "a.HEIC", "a.svg", "a.jpg"] {
            #expect(types(name).isEmpty, "\(name)")
            let file = URL(fileURLWithPath: "/files/" + name)
            #expect(ClipboardFileType.isImage(file), "\(name)")
        }
        let folder = URL(fileURLWithPath: "/files/a.png", isDirectory: true)
        #expect(!ClipboardFileType.isImage(folder))
    }

    private func list(
        _ filters: ClipboardFilters,
        _ items: [ClipboardItem]
    ) -> ClipboardListState {
        ClipboardListState(
            items: items,
            filters: filters,
            now: ClipboardSideRig.now,
            calendar: ClipboardSideRig.calendar
        )
    }

    private let items = [
        ClipboardSideRig.item("words"),
        ClipboardSideRig.item(kind: .image),
        ClipboardSideRig.item(kind: .files, files: ["/x/a.pdf"]),
        ClipboardSideRig.item(
            kind: .files,
            files: ["/x/b.zip", "/x/c.png", "/x/d.pdf"]
        ),
        ClipboardSideRig.item(kind: .files, files: ["/x/e.mp3"]),
    ]

    private func places(_ filters: ClipboardFilters) -> [Int] {
        list(filters, items).rows.compactMap { row in
            items.firstIndex { $0.id == row.id }
        }
    }

    @Test("a type narrows Files alone, by any file of an item")
    func narrows() {
        var filters = ClipboardFilters()
        filters.pick(.pdf)
        #expect(filters.kinds == [.files])
        #expect(places(filters) == [2, 3])
        filters.pick(.audio)
        #expect(places(filters) == [4])
        filters.kinds.insert(.text)
        #expect(places(filters) == [0, 4])
        filters.pick(nil)
        #expect(places(filters) == [0, 2, 3, 4])
    }

    @Test("Images finds a copied picture file, beside a type too")
    func pictureFiles() {
        var filters = ClipboardFilters(kinds: [.image])
        #expect(places(filters) == [1, 3])
        filters.pick(.audio)
        #expect(places(filters) == [1, 3, 4])
        filters.pick(nil)
        #expect(places(filters) == [1, 2, 3, 4])
    }

    @Test("turning Files off takes the type along")
    func goesWithFiles() {
        var filters = ClipboardFilters()
        filters.pick(.pdf)
        filters.toggle(.files)
        #expect(filters == ClipboardFilters())
        filters.pick(.pdf)
        filters.stepKind(1, wrap: true)
        filters.toggle(.files)
        #expect(filters.fileType == nil)
    }

    @Test("⌥← and ⌥→ step the types, from another filter Files alone")
    func steps() {
        var filters = ClipboardFilters(kinds: [.text, .image])
        filters.stepFileType(1, wrap: true)
        #expect(filters.kinds == [.files])
        #expect(filters.fileType == .documents)
        filters.stepFileType(1, wrap: true)
        #expect(filters.fileType == .pdf)
        filters.stepFileType(-1, wrap: true)
        filters.stepFileType(-1, wrap: true)
        #expect(filters.fileType == nil)
        #expect(filters.kinds == [.files])
        filters.stepFileType(-1, wrap: false)
        #expect(filters.fileType == nil)
        filters.stepFileType(-1, wrap: true)
        #expect(filters.fileType == .other)
        filters = ClipboardFilters()
        filters.stepFileType(-1, wrap: true)
        #expect(filters.fileType == .other)
    }

    @Test("the row goes by the file the chips found")
    func names() throws {
        LocalizationManager.shared.select("en")
        func title(_ filters: ClipboardFilters) throws -> String {
            let row = list(filters, [items[3]]).rows.first
            return ClipboardText.title(try #require(row)).text
        }
        var filters = ClipboardFilters()
        #expect(try title(filters) == "b.zip and 2 more")
        filters.kinds = [.files]
        #expect(try title(filters) == "b.zip and 2 more")
        filters.kinds = [.files, .image]
        #expect(try title(filters) == "b.zip and 2 more")
        filters.pick(.pdf)
        filters.toggle(.image)
        #expect(try title(filters) == "d.pdf and 2 more")
        #expect(
            try title(ClipboardFilters(kinds: [.image]))
                == "c.png and 2 more"
        )
        // A query's own find comes first.
        let found = "b.zip"
        let match = ClipboardMatch(
            id: items[3].id,
            place: .file(0),
            text: found,
            range: found.startIndex..<found.endIndex
        )
        let searched = ClipboardListState(
            items: [items[3]],
            matches: [match],
            filters: filters,
            now: ClipboardSideRig.now,
            calendar: ClipboardSideRig.calendar
        )
        let row = try #require(searched.rows.first)
        #expect(ClipboardText.title(row).text == "b.zip and 2 more")
    }

    @Test("VoiceOver hears the type between the kind and the date")
    func spoken() {
        LocalizationManager.shared.select("en")
        var filters = ClipboardFilters(kinds: [.files])
        #expect(ClipboardText.spoken(filters) == "Files, Any Time")
        filters.pick(.pdf)
        #expect(ClipboardText.spoken(filters) == "Files, PDF, Any Time")
    }
}
