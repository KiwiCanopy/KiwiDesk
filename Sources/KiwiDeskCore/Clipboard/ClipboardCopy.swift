import CryptoKit
import Foundation

/// One copy as captured, before the store holds it (#4167).
public struct ClipboardCopy: Sendable {
    public enum Content: Sendable {
        case text(String)
        /// The bytes as copied, their uniform type identifier and
        /// the small preview stored beside them.
        case image(Data, type: String, preview: Data?)
        case files([URL])
    }

    public let content: Content
    public let date: Date
    public let sourceApp: String?

    public init(_ content: Content, date: Date, sourceApp: String?) {
        self.content = content
        self.date = date
        self.sourceApp = sourceApp
    }

    static let textType = "public.utf8-plain-text"
    static let previewType = "public.png"

    /// The longest preview line kept, in characters: the index is
    /// rewritten at every copy, so a line in it stays short.
    static let previewLimit = 200

    var kind: ClipboardKind {
        switch content {
        case .text: return .text
        case .image: return .image
        case .files: return .files
        }
    }

    var files: [URL] {
        if case .files(let urls) = content { return urls }
        return []
    }

    /// What goes into sealed files; a file copy has none.
    var parts: [(role: ClipboardBlob.Role, type: String, data: Data)] {
        switch content {
        case .text(let text):
            return [(.original, Self.textType, Data(text.utf8))]
        case .image(let data, let type, let preview):
            return [(.original, type, data)]
                + (preview.map { [(.preview, Self.previewType, $0)] } ?? [])
        case .files:
            return []
        }
    }

    var digest: Data {
        var hash = SHA256()
        hash.update(data: Data(kind.rawValue.utf8))
        switch content {
        case .text(let text): hash.update(data: Data(text.utf8))
        case .image(let data, _, _): hash.update(data: data)
        case .files(let urls):
            for url in urls {
                // A path holds no NUL, so the list reads one way.
                hash.update(data: Data([0]) + Data(url.path.utf8))
            }
        }
        return Data(hash.finalize())
    }

    var previewLine: String? {
        guard case .text(let text) = content else { return nil }
        return Self.previewLine(of: text)
    }

    /// The first line with anything on it, its runs of white space
    /// single, cut to `previewLimit`.
    static func previewLine(of text: String) -> String {
        let start = text.drop { $0.isWhitespace }
        // Twice the limit leaves room for collapsing; the rest of a
        // very long line is never walked.
        let line = start.prefix(previewLimit * 2).prefix { !$0.isNewline }
        return String(
            line.split(whereSeparator: \.isWhitespace)
                .joined(separator: " ")
                .prefix(previewLimit)
        )
    }

    /// Whether one text only extends or trims the other, at its
    /// start or its end (#4167 ▸ What is kept).
    static func extendsOrTrims(_ old: String, _ new: String) -> Bool {
        let (short, long) =
            old.utf8.count <= new.utf8.count ? (old, new) : (new, old)
        guard !short.isEmpty else { return false }
        return long.hasPrefix(short) || long.hasSuffix(short)
    }
}
