import Foundation

/// This test process's private temp root (#2518), removed at its
/// exit; a root whose process died first is swept by the next
/// run. Twinned like `TestCore.swift`, and a build system may load
/// both test modules into one process, so each claim mints its own
/// root.
/// `TestScratchCensusTests` holds every temp-dir and scratch
/// defaults spelling in `Tests/` to this file.
let testTemporaryDirectory: URL = TestScratch.claimRoot()

/// A fresh scratch `UserDefaults`, held in memory: removing a real
/// suite per test opens dozens of files at once in the user's
/// cfprefsd, and at its limit no app can save a setting (#4413).
func makeScratchDefaults() -> UserDefaults {
    ScratchDefaults(suiteName: TestScratch.defaultsBacking)!
}

/// Foundation's typed getters and setters all go through the three
/// keyed methods here, so its coercions hold; `ScratchDefaultsTests`
/// reds if one stops. Posts no KVO and no `didChangeNotification`.
private final class ScratchDefaults: UserDefaults {
    private let lock = NSLock()
    private var values: [String: Any] = [:]
    private var registered: [String: Any] = [:]

    override func object(forKey key: String) -> Any? {
        lock.withLock { values[key] ?? registered[key] }
    }

    override func set(_ value: Any?, forKey key: String) {
        guard let value else { return removeObject(forKey: key) }
        // A real suite raises on these too.
        precondition(
            PropertyListSerialization.propertyList(
                value,
                isValidFor: .binary
            ),
            "\(key): not a property list"
        )
        let stored = (value as AnyObject).copy()
        lock.withLock { values[key] = stored }
    }

    override func removeObject(forKey key: String) {
        lock.withLock { values[key] = nil }
    }

    override func register(defaults: [String: Any]) {
        lock.withLock { registered.merge(defaults) { $1 } }
    }

    override func dictionaryRepresentation() -> [String: Any] {
        lock.withLock { registered.merging(values) { $1 } }
    }

    override func synchronize() -> Bool { true }
}

/// The sweep behind `testTemporaryDirectory`. Every name carries
/// its owner's pid, so a run removes its own entries at exit and a
/// dead process's at the next claim, never a live sibling run's.
enum TestScratch {
    static let rootPrefix = "kiwi-run-"
    static let defaultsPrefix = "kiwi-test-defaults-"
    /// The suite every scratch store is opened on and none writes: a
    /// method `ScratchDefaults` leaves alone misses into it, never
    /// into the test process's own domain.
    static let defaultsBacking = "\(defaultsPrefix)\(getpid())-backing"

    static let systemTemp = URL(
        fileURLWithPath: NSTemporaryDirectory(),
        isDirectory: true
    )
    static let preferences = FileManager.default
        .homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Preferences", isDirectory: true)

    static func claimRoot() -> URL {
        start()
        let root = systemTemp.appendingPathComponent(
            // Short: a socket under it must fit `sun_path`.
            "\(rootPrefix)\(getpid())-\(UUID().uuidString.prefix(8))",
            isDirectory: true
        )
        try! FileManager.default.createDirectory(
            at: root,
            withIntermediateDirectories: true
        )
        return root
    }

    /// Once per process: sweeps dead runs' entries and arms the
    /// exit sweep of this run's own.
    static func start() { _ = started }

    private static let started: Void = {
        sweep(temp: systemTemp, preferences: preferences) {
            !isAlive($0)
        }
        atexit {
            let own = getpid()
            TestScratch.sweep(
                temp: TestScratch.systemTemp,
                preferences: TestScratch.preferences
            ) { $0 == own }
        }
    }()

    /// Removes every temp root under `temp` and every scratch plist
    /// under `preferences` whose owner pid `doomed` names. A plist is
    /// left by a checkout older than #4413, so that half may go once
    /// none is in use; the file alone goes, since cfprefsd would
    /// write a touched domain back.
    static func sweep(
        temp: URL,
        preferences: URL,
        doomed: (pid_t) -> Bool
    ) {
        let files = FileManager.default
        for entry in (try? files.contentsOfDirectory(atPath: temp.path)) ?? []
        {
            guard let pid = owner(of: entry, prefix: rootPrefix),
                doomed(pid)
            else { continue }
            try? files.removeItem(at: temp.appendingPathComponent(entry))
        }
        let plists =
            (try? files.contentsOfDirectory(atPath: preferences.path)) ?? []
        for entry in plists where entry.hasSuffix(".plist") {
            let name = String(entry.dropLast(".plist".count))
            guard let pid = owner(of: name, prefix: defaultsPrefix),
                doomed(pid)
            else { continue }
            try? files.removeItem(
                at: preferences.appendingPathComponent(entry)
            )
        }
    }

    /// The pid `name` was minted under: the digits after
    /// `prefix`, ending the name or a `-`.
    static func owner(of name: String, prefix: String) -> pid_t? {
        guard name.hasPrefix(prefix) else { return nil }
        let digits = name.dropFirst(prefix.count)
            .prefix { $0 != "-" }
        guard !digits.isEmpty, digits.allSatisfy(\.isNumber) else {
            return nil
        }
        return pid_t(digits)
    }

    static func isAlive(_ pid: pid_t) -> Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }
}
