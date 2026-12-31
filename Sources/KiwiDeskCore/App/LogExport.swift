import AppKit
import Foundation

/// Read-only export of KiwiDesk's own unified-log lines (#1209):
/// the `/usr/bin/log show` query a bug report needs — the
/// subsystem, a time range, compact style — written to a file the
/// user chose. It changes nothing about how the log is WRITTEN;
/// `CoreLog` owns that. The Settings export button takes its
/// arguments from the one derivation here.
public struct LogExport: Sendable {
    /// How far back the export reaches.
    public enum Range: Equatable, Sendable {
        /// The last `seconds`, rounded up to whole minutes for
        /// `log show --last`.
        case last(TimeInterval)
        /// Everything since a moment — KiwiDesk's launch, say.
        case since(Date)
    }

    /// The ranges Settings and `export_log` offer (#1209, #4364):
    /// presets only, never a custom length.
    public enum Choice: String, CaseIterable, Identifiable, Sendable {
        case last15Minutes = "last_15_minutes"
        case lastHour = "last_hour"
        case sinceLaunch = "since_launch"

        public var id: String { rawValue }

        /// `sinceLaunch` is THIS process's launch — a crash
        /// relaunch excludes the crash, which is the macOS crash
        /// report's job. The current process always has a launch
        /// date; the hour is a stand-in for a nil that does not
        /// occur, chosen over a trap.
        public var range: Range {
            switch self {
            case .last15Minutes: return .last(15 * 60)
            case .lastHour: return .last(60 * 60)
            case .sinceLaunch:
                return .since(
                    NSRunningApplication.current.launchDate
                        ?? Date(timeIntervalSinceNow: -60 * 60)
                )
            }
        }
    }

    /// What the export did. `.empty` means the store answered no
    /// line for the range, and no file was written — a file
    /// holding only the tool's header is worse than none.
    public enum Outcome: Equatable, Sendable {
        case written(lines: Int)
        case empty
    }

    public enum Failure: Error, Sendable {
        /// `log show` exited non-zero; `stderr` is its complaint.
        case toolFailed(status: Int32, stderr: String)
        case writeFailed(URL)
    }

    /// One run of the tool: exit status and both streams.
    public struct ToolResult: Sendable {
        public var status: Int32
        public var stdout: Data
        public var stderr: Data

        public init(status: Int32, stdout: Data, stderr: Data) {
            self.status = status
            self.stdout = stdout
            self.stderr = stderr
        }
    }

    /// The tool runner — the live `/usr/bin/log` by default, a
    /// fake in tests so no suite spawns a process (tests-machine.md).
    public var run: @Sendable ([String]) throws -> ToolResult

    /// The home folder, written as `~` in the file: its path names
    /// the Mac account, and the file may land in public (#4538).
    var home = NSHomeDirectory()

    public init(
        run: @escaping @Sendable ([String]) throws -> ToolResult =
            LogExport.runLogTool
    ) {
        self.run = run
    }

    /// The `log show` arguments for `range` — the one place the
    /// predicate, the style and the range spelling live.
    public static func arguments(
        for range: Range,
        now: Date = Date()
    ) -> [String] {
        var arguments = [
            "show",
            "--predicate",
            "subsystem == \"\(KiwiLog.subsystem)\"",
            "--style", "compact",
        ]
        switch range {
        case .last(let seconds):
            let minutes = max(1, Int((seconds / 60).rounded(.up)))
            arguments += ["--last", "\(minutes)m"]
        case .since(let start):
            arguments += ["--start", startFormatter.string(from: start)]
        }
        return arguments
    }

    /// Runs the query and writes `header`, then every line, to
    /// `destination`. A runner that cannot even start the tool is
    /// named here as `toolFailed`, so the GUI meets no unnamed
    /// error. An empty range still writes no file. `header` takes
    /// no default: a caller says what the file opens with (#3214).
    public func export(
        _ range: Range,
        to destination: URL,
        header: String
    ) throws(Failure) -> Outcome {
        let result: ToolResult
        do {
            result = try run(Self.arguments(for: range))
        } catch is ToolRun.TimedOut {
            let minutes = Int(Self.toolLimit / 60)
            throw Failure.toolFailed(
                status: -1,
                stderr: "the log tool took longer than \(minutes) minutes"
            )
        } catch {
            throw Failure.toolFailed(status: -1, stderr: "\(error)")
        }
        guard result.status == 0 else {
            throw Failure.toolFailed(
                status: result.status,
                stderr: String(decoding: result.stderr, as: UTF8.self)
            )
        }
        let text = String(decoding: result.stdout, as: UTF8.self)
        let lines = Self.logLines(in: text)
        guard lines > 0 else { return .empty }
        do {
            try Data(Self.hiding(home: home, in: header + text).utf8)
                .write(to: destination, options: .atomic)
        } catch {
            throw Failure.writeFailed(destination)
        }
        return .written(lines: lines)
    }

    /// `text` with `home` as `~`, a folder name that goes on in a
    /// letter, digit, `_` or `-` left alone.
    static func hiding(home: String, in text: String) -> String {
        guard home.count > 1 else { return text }
        let names = spellings(of: home)
            .map(NSRegularExpression.escapedPattern(for:))
        return text.replacingOccurrences(
            of: "(?:\(names.joined(separator: "|")))(?![\\p{L}\\p{N}_-])",
            with: "~",
            options: [.regularExpression, .caseInsensitive]
        )
    }

    /// `home` as a log line may spell it: itself or what it links to,
    /// plain or as in a URL, each accent as one character or two.
    private static func spellings(of home: String) -> [String] {
        let resolved = URL(fileURLWithPath: home)
            .resolvingSymlinksInPath().path
        let forms = [home, resolved].filter { $0.count > 1 }.flatMap {
            [
                $0.precomposedStringWithCanonicalMapping,
                $0.decomposedStringWithCanonicalMapping,
            ]
        }
        let encoded = forms.compactMap {
            $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)
        }
        // Longest first, so one that starts another cannot cut it.
        return (forms + encoded).sorted {
            $0.unicodeScalars.count > $1.unicodeScalars.count
        }
    }

    /// Lines carrying a log entry — the compact style prints a
    /// column header even for an empty range, which is not one.
    static func logLines(in text: String) -> Int {
        text.split(whereSeparator: \.isNewline).filter {
            !$0.hasPrefix("Timestamp")
                && !$0.trimmingCharacters(in: .whitespaces).isEmpty
        }.count
    }

    /// `KiwiDesk-log-2026-09-02-10-15.txt`: sorts by time, safe on
    /// every filesystem, and names the app so a Desktop full of
    /// exports still reads.
    public static func defaultFilename(now: Date = Date()) -> String {
        "KiwiDesk-log-\(filenameFormatter.string(from: now)).txt"
    }

    /// `log show --start` takes local wall-clock time in this shape.
    private static let startFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    private static let filenameFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm"
        return formatter
    }()

    /// Seconds the tool may take (#4364).
    static let toolLimit: TimeInterval = 600

    /// The live tool. Blocking — a caller runs it off the main
    /// actor through `BlockingCall`. The limit is for a tool that
    /// hangs, far past what a long range takes.
    @Sendable
    public static func runLogTool(_ arguments: [String]) throws
        -> ToolResult
    {
        let run = try ToolRun.capture(
            "/usr/bin/log",
            arguments,
            timeout: toolLimit
        )
        return ToolResult(
            status: run.status,
            stdout: run.stdout,
            stderr: run.stderr
        )
    }
}
