import Foundation
import UniformTypeIdentifiers

/// What a copied file is, by its name alone (#4640): nothing more is
/// stored, and a file that is gone by now still has one. Every file
/// but an image is of one type, save that a PDF is a document too.
enum ClipboardFileType: CaseIterable, Hashable {
    case documents
    case pdf
    case audio
    case video
    case archives
    case folders
    case other

    func holds(_ file: URL) -> Bool {
        switch self {
        case .pdf:
            return file.pathExtension.lowercased() == "pdf"
                && Self.of(file) == .documents
        case .documents, .audio, .video, .archives, .folders, .other:
            return Self.of(file) == self
        }
    }

    static func isImage(_ file: URL) -> Bool {
        !isFolder(file) && type(of: file)?.conforms(to: .image) == true
    }

    /// nil for an image, which the Images chip finds.
    private static func of(_ file: URL) -> ClipboardFileType? {
        if isFolder(file) { return .folders }
        let name = file.pathExtension.lowercased()
        if documentNames.contains(name) || packageNames.contains(name) {
            return .documents
        }
        if videoNames.contains(name) { return .video }
        if archiveNames.contains(name) { return .archives }
        guard let type = type(of: file) else { return .other }
        // First, since an SVG is text as well.
        if type.conforms(to: .image) { return nil }
        if type.conforms(to: .audio) { return .audio }
        if type.conforms(to: .movie) { return .video }
        if type.conforms(to: .archive) { return .archives }
        let documents: [UTType] = [
            .text, .compositeContent, .spreadsheet, .presentation,
        ]
        return documents.contains(where: type.conforms)
            ? .documents : .other
    }

    /// Names macOS 27.3 knows no useful type for by itself: another
    /// app may add one, and the answer must not hang on that. `ts` it
    /// takes for a video stream, where nearly every one is TypeScript.
    private static let documentNames: Set<String> = [
        "doc", "odt", "ods", "odp",
        "ts", "tsx", "jsx", "toml", "go", "rs", "kt", "cs", "sql", "lua",
        "tex", "bib", "srt", "eml", "msg", "mobi", "azw3",
    ]
    /// Documents that may be a folder on the disk.
    private static let packageNames: Set<String> = [
        "rtfd", "pages", "numbers", "key",
    ]
    private static let videoNames: Set<String> = ["mkv", "vob", "mts"]
    private static let archiveNames: Set<String> = [
        "rar", "zst", "lz4", "deb", "rpm",
    ]

    /// Finder ends a folder's location in a slash; one that an app
    /// writes without it reads as a file. A package, such as an app,
    /// has the slash too and is no folder to the user.
    private static func isFolder(_ file: URL) -> Bool {
        guard file.hasDirectoryPath else { return false }
        return !packageNames.contains(file.pathExtension.lowercased())
            && type(of: file)?.conforms(to: .package) != true
    }

    private static func type(of file: URL) -> UTType? {
        guard !file.pathExtension.isEmpty else { return nil }
        return file.hasDirectoryPath
            ? UTType(
                filenameExtension: file.pathExtension,
                conformingTo: .directory
            ) : UTType(filenameExtension: file.pathExtension)
    }
}
