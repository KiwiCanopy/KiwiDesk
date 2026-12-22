// Spike for #4167, never merged. Saves the general pasteboard's
// items in memory and puts them back on SIGTERM, SIGINT or after a
// deadline, unless someone else wrote the pasteboard meanwhile:
// then the newer copy wins and nothing is restored. Real input
// (an event no process posted) or a foreign write creates the
// abort file the run checks. Logs counts, type names and a short
// digest, never contents. `--tap-only <s>` touches no pasteboard.
import AppKit
import CryptoKit

let args = Array(CommandLine.arguments.dropFirst())
let tapOnly = args.first == "--tap-only"
let deadline = Double(args.last ?? "") ?? 900
let env = ProcessInfo.processInfo.environment
let oursPath = env["CLIPPROBE_OURS"] ?? "/tmp/clipprobe.ours"
let abortPath = env["CLIPPROBE_ABORT"] ?? "/tmp/clipprobe.abort"
let board = NSPasteboard.general

func say(_ line: String) {
    print(
        "\(String(format: "%.3f", Date().timeIntervalSince1970)) "
            + "[keeper] \(line)"
    )
    fflush(stdout)
}

func abort(_ reason: String) {
    guard !FileManager.default.fileExists(atPath: abortPath) else { return }
    FileManager.default.createFile(
        atPath: abortPath,
        contents: reason.data(using: .utf8)
    )
    say("ABORT: \(reason)")
}

func digest() -> String {
    var hasher = SHA256()
    for item in board.pasteboardItems ?? [] {
        for type in item.types {
            hasher.update(data: Data(type.rawValue.utf8))
            hasher.update(data: item.data(forType: type) ?? Data())
        }
    }
    return hasher.finalize().prefix(6)
        .map { String(format: "%02x", $0) }.joined()
}

let saved: [[(NSPasteboard.PasteboardType, Data)]] =
    tapOnly
    ? []
    : (board.pasteboardItems ?? []).map { item in
        item.types.compactMap { type in
            item.data(forType: type).map { (type, $0) }
        }
    }
let startCount = board.changeCount
var foreign = false
if !tapOnly {
    say(
        "saved \(saved.count) item(s), change \(startCount), "
            + "digest \(digest())"
    )
}

/// A change count is ours once a probe has recorded it.
func isOurs(_ count: Int) -> Bool {
    let text =
        (try? String(contentsOfFile: oursPath, encoding: .utf8))
        ?? ""
    return text.split(separator: "\n").contains { Int($0) == count }
}

var lastCount = startCount
let poll = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
    let now = board.changeCount
    guard now != lastCount, !tapOnly else { return }
    lastCount = now
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
        if !isOurs(now) {
            foreign = true
            abort("change \(now) was not written by the spike")
        }
    }
}

// Real input: an event whose source pid is 0 was not posted.
let mask: CGEventMask = [
    CGEventType.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown,
    .mouseMoved, .scrollWheel, .leftMouseDragged,
].reduce(0) { $0 | (1 << $1.rawValue) }
let tap = CGEvent.tapCreate(
    tap: .cgSessionEventTap,
    place: .headInsertEventTap,
    options: .listenOnly,
    eventsOfInterest: mask,
    callback: { _, type, event, _ in
        let source = event.getIntegerValueField(.eventSourceUnixProcessID)
        if source == 0 { abort("real input (event type \(type.rawValue))") }
        return Unmanaged.passUnretained(event)
    },
    userInfo: nil
)
if let tap {
    let loop = CFMachPortCreateRunLoopSource(nil, tap, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), loop, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    say("input tap on")
} else {
    abort("no input tap, so real input would go unseen")
}

func finish() -> Never {
    // A foreign write may still owe its 1 s check: let it land.
    RunLoop.main.run(until: Date().addingTimeInterval(1.3))
    if tapOnly {
        say("tap-only done")
        exit(0)
    }
    if foreign
        || !isOurs(board.changeCount)
            && board.changeCount != startCount
    {
        say(
            "not restoring: someone else's copy is newer, change "
                + "\(board.changeCount)"
        )
        exit(0)
    }
    board.clearContents()
    let items = saved.map { pairs -> NSPasteboardItem in
        let item = NSPasteboardItem()
        for (type, data) in pairs { item.setData(data, forType: type) }
        return item
    }
    if !items.isEmpty { board.writeObjects(items) }
    say(
        "restored \(items.count) item(s), change \(board.changeCount), "
            + "digest \(digest())"
    )
    exit(0)
}

var sources: [DispatchSourceSignal] = []
for sig in [SIGTERM, SIGINT] {
    signal(sig, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
    source.setEventHandler { finish() }
    source.resume()
    sources.append(source)
}
DispatchQueue.main.asyncAfter(deadline: .now() + deadline) { finish() }
withExtendedLifetime(poll) { RunLoop.main.run() }
