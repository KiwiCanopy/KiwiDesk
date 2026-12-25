import Foundation

/// How a text's formatting is kept beside it (#4167). A text is one
/// item however it is formatted.
extension ClipboardStore {
    /// Whether `twin` still holds all `copy` brings: every part of
    /// it, and an original that opens. A copy without formatting asks
    /// for none, so the same words as plain text strip nothing; one
    /// with any wants the very same set.
    func isWhole(
        _ twin: ClipboardItem,
        beside copy: ClipboardCopy
    ) -> Bool {
        guard !copy.parts.isEmpty else { return true }
        return (try? data(of: twin.id)) != nil
            && copy.parts.allSatisfy {
                $0.role == .formatting || twin.blob($0.role) != nil
            }
            && (copy.formatting.isEmpty
                || twin.formattingBlobs.count == copy.formatting.count
                    && (try? formatting(of: twin.id)) == copy.formatting)
    }
}
