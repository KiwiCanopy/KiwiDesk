import KiwiDeskCore

/// The Clipboard side's footer hints (#4167), each after its keys.
extension ClipboardText {
    static func hintPaste(_ keys: String) -> String {
        L("clipboard.footer.paste", "%1$@ Paste", keys)
    }

    static func hintCopy(_ keys: String) -> String {
        L("clipboard.footer.copy", "%1$@ Copy", keys)
    }

    static func hintPastePlain(_ keys: String) -> String {
        L("clipboard.footer.paste_plain", "%1$@ Paste as plain text", keys)
    }

    static func hintCopyPlain(_ keys: String) -> String {
        L("clipboard.footer.copy_plain", "%1$@ Copy as plain text", keys)
    }

    static func hintFavorite(_ keys: String) -> String {
        L("clipboard.footer.favorite", "%1$@ Favorite", keys)
    }

    static func hintUnfavorite(_ keys: String) -> String {
        L("clipboard.footer.unfavorite", "%1$@ Unfavorite", keys)
    }

    static func hintDelete(_ keys: String) -> String {
        L("clipboard.footer.delete", "%1$@ Delete", keys)
    }

    static func hintFilter(_ keys: String) -> String {
        L("clipboard.footer.filter", "%1$@ Filter", keys)
    }

    static func hintFileType(_ keys: String) -> String {
        L("clipboard.footer.file_type", "%1$@ File type", keys)
    }

    static func hintQuickPaste(_ keys: String) -> String {
        L("clipboard.footer.quick_paste", "%1$@ Quick paste", keys)
    }

    static func hintQuickCopy(_ keys: String) -> String {
        L("clipboard.footer.quick_copy", "%1$@ Quick copy", keys)
    }
}
