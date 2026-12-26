import KiwiDeskCore
import SwiftUI

/// The pinned footer: the phase's status and its buttons (#1542
/// ruling ▸ States): Download, then Install and Relaunch (#4305).
/// Return takes the filled button; Escape puts the window away and
/// never cancels a download.
struct UpdateWindowFooter: View {
    @ObservedObject var session: UpdateSession
    /// The popup's width (#4305): the status over the buttons.
    var stacked = false
    /// The pressed button leaves with its phase; VoiceOver moves
    /// to the one that replaces it.
    @AccessibilityFocusState private var answerFocused: Bool
    /// With keyboard navigation on, the window rests on its
    /// answer rather than on the first link in the notes.
    @FocusState private var primaryFocused: Bool
    /// Later or Cancel, whichever is drawn.
    @FocusState private var otherFocused: Bool
    /// Cancel had the focus when it went: a Space meant for it must
    /// not press the next filled button.
    @State private var cancelLeft = false
    @State private var ring = FocusRingWindow.Reader()

    var body: some View {
        layout
            .updateFooterBar()
            .background {
                FocusRingWindow(reader: ring).frame(width: 0, height: 0)
            }
            // Before the buttons change: a removed button's focus
            // jumps to the first link (#4305). Every step removes
            // one or disables Cancel.
            .onReceive(session.$phase) { next in
                guard next.step != session.phase.step else { return }
                if primaryFocused { primaryFocused = false }
                guard otherFocused else { return }
                cancelLeft = !session.phase.hasPrimary
                otherFocused = false
            }
            .onChange(of: session.phase.step) {
                answerFocused = true
                guard session.phase.hasPrimary else { return }
                if ring.isFree, !cancelLeft { primaryFocused = true }
                cancelLeft = false
            }
            .onAppear { primaryFocused = true }
    }

    @ViewBuilder private var layout: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 10) {
                if hasStatus { status }
                HStack(spacing: 12) {
                    Spacer(minLength: 0)
                    buttons
                }
            }
        } else {
            HStack(spacing: 12) {
                status
                    .frame(maxWidth: .infinity, alignment: .leading)
                buttons
            }
        }
    }

    // MARK: - Status

    private var hasStatus: Bool {
        switch session.phase {
        case .found: return false
        case .ready: return session.installsAtQuit
        default: return true
        }
    }

    @ViewBuilder private var status: some View {
        switch session.phase {
        case .found:
            Spacer(minLength: 0)
        case .downloading(let received, let expected):
            progress(
                fraction: session.phase.fraction,
                text: Self.downloadText(received, expected)
            )
        case .preparing:
            progress(fraction: nil, text: Self.preparingText)
        case .ready:
            if session.installsAtQuit {
                Text(Self.readyText)
                    .font(.system(size: 12))
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Spacer(minLength: 0)
            }
        case .installing:
            progress(fraction: nil, text: Self.installingText)
        case .failed(let failure):
            Label {
                Text(Self.failureText(failure))
                    .foregroundStyle(SettingsTheme.ink2)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(SettingsTheme.warningInk)
            }
            .font(.system(size: 12))
        }
    }

    private func progress(fraction: Double?, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let fraction {
                    ProgressView(value: fraction)
                } else {
                    ProgressView()
                }
            }
            .progressViewStyle(.linear)
            .accessibilityLabel(text)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(SettingsTheme.ink2)
                .accessibilityHidden(true)
        }
    }

    @MainActor
    static func downloadText(_ received: UInt64, _ expected: UInt64?)
        -> String
    {
        let done = bytes(received)
        guard let expected else {
            return L(
                "update.window.downloading",
                "Downloading… %1$@",
                done
            )
        }
        return L(
            "update.window.downloading_of",
            "Downloading… %1$@ of %2$@",
            done,
            bytes(max(received, expected))
        )
    }

    private static func bytes(_ count: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.zeroPadsFractionDigits = true
        return formatter.string(fromByteCount: Int64(clamping: count))
    }

    @MainActor static var preparingText: String {
        L("update.window.preparing", "Preparing…")
    }

    /// True once the installer waits for KiwiDesk to quit.
    @MainActor static var readyText: String {
        L(
            "update.window.ready",
            "The update is ready. It also installs when you quit "
                + "KiwiDesk."
        )
    }

    @MainActor static var installingText: String {
        L(
            "update.window.installing",
            "Installing… KiwiDesk quits and comes back in a moment."
        )
    }

    /// What VoiceOver hears when Sparkle moves the window to a
    /// phase; nil for one that is never announced.
    @MainActor
    static func announcement(_ phase: UpdateWindowPhase) -> String? {
        switch phase {
        case .preparing: return preparingText
        case .ready: return readyText
        case .installing: return installingText
        case .failed(let failure): return failureText(failure)
        case .found, .downloading: return nil
        }
    }

    @MainActor
    static func failureText(_ failure: UpdateFailure) -> String {
        switch failure {
        case .download:
            return L(
                "update.window.failed_download",
                "The download didn't finish."
            )
        case .install:
            return L(
                "update.window.failed_install",
                "The installation didn't finish."
            )
        case .quit:
            return L(
                "update.window.failed_quit",
                "KiwiDesk didn't quit to install the update."
            )
        }
    }

    // MARK: - Buttons

    @ViewBuilder private var buttons: some View {
        switch session.phase {
        case .found:
            later
            primary(
                L("update.window.download", "Download"),
                action: session.download
            )
        case .ready:
            later
            primary(
                L("update.window.install", "Install and Relaunch"),
                action: session.install
            )
        case .downloading, .preparing, .installing:
            Button(L("update.window.cancel", "Cancel"), action: session.cancel)
                .settingsActionButton()
                .disabled(!session.canCancel)
                .focused($otherFocused)
                .accessibilityFocused($answerFocused)
                .background { escapeRoute }
        case .failed:
            later
            primary(
                L("update.window.try_again", "Try Again"),
                action: session.tryAgain
            )
        }
    }

    /// Escape as a hidden `.cancelAction` button (#859): Cancel
    /// takes no key, so Escape only puts the window away.
    private var escapeRoute: some View {
        Button(L("update.window.later", "Later"), action: session.close)
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
    }

    private var later: some View {
        Button(L("update.window.later", "Later"), action: session.later)
            .settingsActionButton()
            .keyboardShortcut(.cancelAction)
            .focused($otherFocused)
    }

    private func primary(
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(title, action: action)
            .kiwiProminentButton()
            .keyboardShortcut(.defaultAction)
            .focused($primaryFocused)
            .accessibilityFocused($answerFocused)
    }
}

/// "What's new"'s footer: one Done, which Return and Escape both
/// answer — the notes are read, there is nothing to decline.
struct WhatsNewFooter: View {
    let done: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            Button(L("update.window.done", "Done"), action: done)
                .kiwiProminentButton()
                .keyboardShortcut(.defaultAction)
                .focused($focused)
        }
        .updateFooterBar()
        .onAppear { focused = true }
        // Escape answers Done too; a Button cannot carry both.
        .onExitCommand(perform: done)
    }
}

extension View {
    /// Every update window's pinned footer bar: on the window's
    /// ground with no ground of its own, set off by its hairline
    /// (#3111).
    func updateFooterBar() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(minHeight: 60)
            .overlay(alignment: .top) {
                Rectangle().fill(SettingsTheme.hairline).frame(height: 1)
            }
    }
}
