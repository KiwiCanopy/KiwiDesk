import AppKit
import KiwiDeskCore
import SwiftUI

/// Login item row (`general.login_item.start`, #576, #678, #864, #1071).
///
/// Controls `SMAppService` login item; crash restart is handled by CLI
/// `kiwidesk service` (#1068). Reads and writes async via `AutoStartManager`.
/// Core returns `AutoStartStatus`, GUI renders copy (#96); greys when
/// unregisterable (#171, #342).
struct LoginItemCard: View {
    @ObservedObject var model: SettingsModel
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.kiwiDeskReduceMotion)
    private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ToggleRow(
                label: startLabel,
                isOn: loginBinding,
                help: startHelp,
                disabled: loginInert
            )
            notices
        }
        .onAppear { model.refreshAutoStart() }
        .onReceive(
            NotificationCenter.default.publisher(
                for: NSApplication.didBecomeActiveNotification
            )
        ) { _ in model.refreshAutoStart() }
    }

    /// The checkbox's label (#818, #864).
    private var startLabel: String {
        L("general.login_item.start", "Start at login")
    }

    /// Field-level help (#94, #1071), the mechanism after it.
    private var startHelp: String {
        [
            L(
                "general.login_item.start_help_login_only",
                "KiwiDesk opens when you sign in, so your windows "
                    + "are arranged from the start."
            ),
            L(
                "general.login_item.stored_by_macos",
                "Read live from macOS, stored there too — may "
                    + "need approval in System Settings."
            ),
        ].joined(separator: "\n\n")
    }

    /// Toggle greyed state (#171, #342): the durable reason (an
    /// unregisterable copy) comes from the gate resolver, never a
    /// predicate re-derived here — so the grey and the
    /// census-declared gate cannot drift; the transient
    /// load/write block is added on top.
    private var loginInert: Bool {
        model.autoStart.loading
            || model.generalGates
                .inertReason(for: .general(.startAtLogin)) != nil
    }

    /// Drives `.off` ↔ `.atLogin` without modifying service agent (#1071).
    private var loginBinding: Binding<Bool> {
        Binding(
            get: { model.autoStart.status.level.opensAtLogin },
            set: { on in
                guard
                    model.autoStart.status.level != .atLoginWithAutoRestart
                else { return }
                model.setLoginItem(on, reduceMotion: reduceMotion)
            }
        )
    }

    /// The transient live-apply confirmation: "Updating…" while a
    /// change is in flight, then a green check + a level-specific
    /// line that fades on its own. Nothing shows at rest, on the initial
    /// read, or on the greyed unregisterable control — only after a
    /// user-driven change, because the changes apply live and there
    /// is no Save to press.
    @ViewBuilder private var confirmation: some View {
        if model.autoStart.busy {
            Text(L("general.login_item.updating", "Updating…"))
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink2)
        } else if let applied = model.autoStart.applied {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                Text(confirmationText(applied))
            }
            .font(.caption)
            .foregroundStyle(SettingsTheme.groupHeading)
            .transition(.opacity)
        }
    }

    /// Confirmation text for applied auto-start level.
    private func confirmationText(_ level: AutoStartLevel) -> String {
        switch level {
        case .off:
            L(
                "general.login_item.applied_off",
                "KiwiDesk won\u{2019}t start on its own."
            )
        case .atLogin:
            L(
                "general.login_item.applied_at_login",
                "KiwiDesk will open at login."
            )
        case .atLoginWithAutoRestart:
            L(
                "general.login_item.applied_restart",
                "KiwiDesk will open at login and restart if it "
                    + "crashes."
            )
        }
    }

    /// The lines under the checkbox, indented to its label: the
    /// inert reason first, directly under the control, then the
    /// confirmation and the approval notice.
    private var notices: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Checked independently from requiresApproval (#1071).
            if let reason = model.generalGates.inertReason(
                for: .general(.startAtLogin)
            ) {
                Text(GeneralGateHelp.sentence(for: reason))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            confirmation
            approval
        }
        .padding(.leading, ToggleRow.captionIndent)
    }

    /// The approval notice and its way to System Settings.
    @ViewBuilder private var approval: some View {
        if model.autoStart.status.requiresApproval {
            HStack(spacing: 8) {
                Text(
                    L(
                        "general.login_item.requires_approval",
                        "Requires approval in System Settings"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                Button(
                    L(
                        "general.login_item.open_login_items",
                        "Open Login Items"
                    )
                ) {
                    LoginItemManager.openSystemSettingsLoginItems()
                }
                .controlSize(.small)
                .settingsActionButton()
            }
        }
    }
}
