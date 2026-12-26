import Sparkle

/// Where the offer stands (#1542 ruling ▸ States, #4305). Checking
/// and "up to date" have windows of their own and never reach it.
enum UpdateWindowPhase: Equatable {
    case found
    /// `expected` is nil until Sparkle learns the length, or when
    /// the server does not send one.
    case downloading(received: UInt64, expected: UInt64?)
    case preparing
    /// Downloaded: only Install and Relaunch restarts KiwiDesk
    /// (#4305).
    case ready
    /// Only until KiwiDesk quits, or while a password prompt is open.
    case installing
    case failed(UpdateFailure)

    /// The phase an offer opens in: an update Sparkle already
    /// fetched has no download left to ask about.
    init(opening stage: SPUUserUpdateStage) {
        switch stage {
        case .downloaded, .installing: self = .ready
        default: self = .found
        }
    }

    /// The phase without its progress, for what changes only when
    /// the step does — focus, not every downloaded chunk.
    var step: Int {
        switch self {
        case .found: return 0
        case .downloading: return 1
        case .preparing: return 2
        case .ready: return 3
        case .installing: return 4
        case .failed: return 5
        }
    }

    /// Whether the footer draws a filled button.
    var hasPrimary: Bool {
        switch self {
        case .found, .ready, .failed: return true
        case .downloading, .preparing, .installing: return false
        }
    }

    /// How much of the download is in, 0 to 1; nil while the size
    /// is unknown and outside a download.
    var fraction: Double? {
        guard case .downloading(let received, let expected?) = self
        else { return nil }
        return min(Double(received) / Double(max(expected, 1)), 1)
    }

    /// Whether nothing goes on until the user answers.
    var needsUser: Bool {
        switch self {
        case .ready, .failed: return true
        default: return false
        }
    }

    /// Whether the window's close (Escape, ⌘W, the button) is
    /// honoured. It never cancels: a download goes on (#4305).
    var closes: Bool { self != .installing }

    /// Whether the download is done, so a failure is no longer the
    /// download's.
    var pastDownload: Bool {
        switch self {
        case .preparing, .ready, .installing, .failed(.install),
            .failed(.quit):
            return true
        default: return false
        }
    }
}

enum UpdateFailure: Equatable {
    /// The download failed, or the retried check did.
    case download
    /// Preparing or the installer failed after the download.
    case install
    /// KiwiDesk did not quit when the installer asked it to.
    case quit
}

/// What the quick menu's update row says of the offer the driver
/// holds (#4305), derived from its phase at every read.
enum UpdateMenuStep: Equatable {
    case available
    /// `percent` is nil while the size is unknown.
    case downloading(percent: Int?)
    case preparing
    case ready
    case failed

    init(_ phase: UpdateWindowPhase) {
        switch phase {
        case .found: self = .available
        case .downloading:
            self = .downloading(
                percent: phase.fraction.map { Int($0 * 100) }
            )
        case .preparing, .installing: self = .preparing
        case .ready: self = .ready
        case .failed: self = .failed
        }
    }
}
