import Foundation

/// How a text's formatting is kept beside it (#4167). A text is one
/// item however it is formatted.
extension ClipboardStore {
    /// `copy` as it may be kept, best first. One without formatting
    /// takes over what the identical item has, so copying the same
    /// words as plain text strips nothing.
    func versions(of copy: ClipboardCopy) -> [ClipboardCopy] {
        guard copy.kind == .text else { return [copy] }
        let twin = opened?.index.identical(kind: .text, digest: copy.digest)
        let stored = twin.flatMap { try? formatting(of: $0.id) } ?? []
        var out: [ClipboardCopy] = []
        let first = copy.formatting.isEmpty ? stored : copy.formatting
        for formatting in [first, stored, []]
        where out.last?.formatting != formatting {
            out.append(copy.formatted(formatting))
        }
        return out
    }

    /// Whether `twin` still holds all `copy` brings: every part of
    /// it, an original that opens, and the same formatting.
    func isWhole(
        _ twin: ClipboardItem,
        beside copy: ClipboardCopy
    ) -> Bool {
        guard !copy.parts.isEmpty else { return true }
        return (try? data(of: twin.id)) != nil
            && copy.parts.allSatisfy {
                $0.role == .formatting || twin.blob($0.role) != nil
            }
            && twin.formattingBlobs.count == copy.formatting.count
            && (try? formatting(of: twin.id)) == copy.formatting
    }
}
