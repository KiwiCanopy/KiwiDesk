import AppKit

/// Screen Recording as KiwiDesk holds it (#4528): whether window
/// pictures are allowed, and the one act that leads to the
/// permission. Held in `AppVerbState`, whose test twins pin the
/// seams, so no suite makes macOS ask.
public struct PicturePermission {
    /// What `open` does.
    public enum Step: String, Sendable {
        /// Pictures are on; there is nothing to ask.
        case none
        case request
        case systemSettings = "system_settings"
    }

    /// macOS cannot tell a refusal from never having asked.
    static let askedKey = "spaceOverviewAskedScreenRecording"
    static let pane = URL(
        string: "x-apple.systempreferences:"
            + "com.apple.preference.security?Privacy_ScreenCapture"
    )!

    // Seams.
    var access: ScreenCaptureAccess
    var readAsked: () -> Bool
    var noteAsked: () -> Void
    var openPane: @MainActor (URL) -> Void

    /// Not allowed, asks nobody: both `makeTestCore` twins pin it.
    static var refused: PicturePermission {
        PicturePermission(
            access: ScreenCaptureAccess(
                isGranted: { false },
                request: { false }
            ),
            readAsked: { false },
            noteAsked: {},
            openPane: { _ in }
        )
    }

    init(
        access: ScreenCaptureAccess = .live,
        readAsked: @escaping () -> Bool = {
            AppDefaults.store.bool(forKey: askedKey)
        },
        noteAsked: @escaping () -> Void = {
            AppDefaults.store.set(true, forKey: askedKey)
        },
        openPane: @escaping @MainActor (URL) -> Void = {
            SystemSettingsPane.open($0)
        }
    ) {
        self.access = access
        self.readAsked = readAsked
        self.noteAsked = noteAsked
        self.openPane = openPane
    }

    /// macOS refused a picture while its check still said yes, as it
    /// can after the permission is taken back under a running app.
    private var isDenied = false
    /// The user was led to System Settings since, where they may have
    /// allowed it again, which that check cannot tell.
    private var owesTry = false

    @MainActor mutating func isOn() -> Bool {
        guard access.isGranted() else {
            isDenied = false
            owesTry = false
            return false
        }
        return !isDenied
    }

    /// As `isOn`, but a refusal is put to the test once after the user
    /// was led to System Settings.
    @MainActor mutating func isWorthATry() -> Bool {
        if isOn() { return true }
        guard isDenied, owesTry else { return false }
        isDenied = false
        owesTry = false
        return true
    }

    mutating func noteDenied() {
        isDenied = true
        owesTry = false
    }

    /// What `open` would do now. macOS shows its request once per app,
    /// so a later ask leads to its page in System Settings.
    @MainActor mutating func nextStep() -> Step {
        if isOn() { return .none }
        return readAsked() || isDenied ? .systemSettings : .request
    }

    @MainActor mutating func open() -> Step {
        let step = nextStep()
        switch step {
        case .none: break
        case .request:
            noteAsked()
            if access.request() { return .none }
        case .systemSettings:
            openPane(Self.pane)
            owesTry = isDenied
        }
        return step
    }
}

extension KiwiCore {
    /// What `openPicturePermission` did.
    public typealias PicturePermissionStep = PicturePermission.Step

    /// Whether macOS lets KiwiDesk show pictures of other apps'
    /// windows now. Asks nobody.
    public var allowsWindowPictures: Bool { appVerbs.pictures.isOn() }

    /// For an opening of the Space overview: pictures are on, or were
    /// refused and the user has been to System Settings since.
    public func triesWindowPictures() -> Bool {
        appVerbs.pictures.isWorthATry()
    }

    /// What `openPicturePermission` would do now, for a button's words.
    public var nextPicturePermissionStep: PicturePermissionStep {
        appVerbs.pictures.nextStep()
    }

    /// The one way to the permission, for the Space overview's card
    /// and line, its Settings row and `space_overview.open_permission`.
    /// Only the user can allow it, in what this opens, which an open
    /// overview would cover.
    @discardableResult
    public func openPicturePermission() -> PicturePermissionStep {
        if !allowsWindowPictures { _ = mouse.gestures.closeSpaceOverview() }
        return appVerbs.pictures.open()
    }

    /// A capture was refused: pictures count as off until macOS's own
    /// check has said so and then yes again, or a new try works.
    public func noteWindowPicturesDenied() {
        appVerbs.pictures.noteDenied()
    }
}
