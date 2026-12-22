// Spike for #4167, never merged. Saves the general pasteboard's
// items in memory, waits, and puts them back on SIGTERM, SIGINT
// or after a deadline. Logs counts and type names only, never
// contents.
import AppKit
import CryptoKit

let deadline = Double(CommandLine.arguments.dropFirst().first ?? "") ?? 900
let board = NSPasteboard.general
let saved: [[(NSPasteboard.PasteboardType, Data)]] =
    (board.pasteboardItems ?? []).map { item in
        item.types.compactMap { type in
            item.data(forType: type).map { (type, $0) }
        }
    }
func digest() -> String {
    var hasher = SHA256()
    for item in board.pasteboardItems ?? [] {
        for type in item.types {
            hasher.update(data: Data(type.rawValue.utf8))
            hasher.update(data: item.data(forType: type) ?? Data())
        }
    }
    return hasher.finalize().prefix(6).map { String(format: "%02x", $0) }
        .joined()
}
print("keeper: digest \(digest())")
print("keeper: saved \(saved.count) item(s), change \(board.changeCount)")
fflush(stdout)

func restore() -> Never {
    board.clearContents()
    let items = saved.map { pairs -> NSPasteboardItem in
        let item = NSPasteboardItem()
        for (type, data) in pairs { item.setData(data, forType: type) }
        return item
    }
    if !items.isEmpty { board.writeObjects(items) }
    print("keeper: digest \(digest())")
    print(
        "keeper: restored \(items.count) item(s), change \(board.changeCount)"
    )
    fflush(stdout)
    exit(0)
}

var sources: [DispatchSourceSignal] = []
for sig in [SIGTERM, SIGINT] {
    signal(sig, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
    source.setEventHandler { restore() }
    source.resume()
    sources.append(source)
}
DispatchQueue.main.asyncAfter(deadline: .now() + deadline) { restore() }
dispatchMain()
