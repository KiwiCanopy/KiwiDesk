import AppKit
import Combine
import KiwiDeskCore
import SwiftUI

/// The issue list shown in the standalone Config Issues panel
/// (#68 §3.7). Updated by `KiwiCore.onConfigIssuesChange`.
@MainActor
final class ConfigIssuesModel: ObservableObject {
    @Published var issues: [ConfigIssue] = []
    /// Triggers a config reload (the recheck path).
    var onReload: () -> Void = {}
    /// Deletes an unreadable profile by name; the badge clears
    /// itself through the normal config-issues refresh (#246).
    var onDeleteProfile: (String) -> Void = { _ in }
    /// Reveals a profile's JSON in Finder (#246).
    var onRevealProfile: (String) -> Void = { _ in }
    /// Seam for the alert a failed delete shows (#4089).
    var presentFailure: (ProfileFailure) -> Void = { $0.present() }

    /// `onDeleteProfile`'s work in the app.
    func deleteProfile(_ name: String, in core: KiwiCore) {
        do {
            try core.withUserMotion { try core.deleteProfile(named: name) }
        } catch {
            core.onLog("profile delete failed: \(error)")
            presentFailure(.delete(error))
        }
    }
}

/// A standalone small window — reachable straight from the
/// menu-bar badge, so a half-loaded config stays visible and
/// actionable even if Settings never opens (§5.7).
@MainActor
final class ConfigIssuesWindowController: NSObject {
    let model = ConfigIssuesModel()
    private var window: NSWindow?

    func show() {
        if let window {
            NSApp.forceFront(window)
            return
        }
        let window = NSWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: 460,
                height: 320
            ),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L(
            "config_issues.title",
            "Config Issues"
        )
        window.contentView = NSHostingView(
            rootView: LocaleScopedRoot {
                ConfigIssuesView(model: model)
            }
            .environmentObject(LocalizationManager.shared)
        )
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window
        NSApp.forceFront(window)
    }
}

/// Displays load/validation errors with their source files (§3.7, #31, #39).
struct ConfigIssuesView: View {
    @ObservedObject var model: ConfigIssuesModel
    @EnvironmentObject private var localization: LocalizationManager

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.issues.isEmpty {
                emptyState
            } else {
                header
                ScrollView {
                    VStack(
                        alignment: .leading,
                        spacing: 8
                    ) {
                        ForEach(model.issues) { issue in
                            row(issue)
                        }
                    }
                }
            }
            HStack {
                Spacer()
                Button(
                    L(
                        "config_issues.reload",
                        "Reload config"
                    )
                ) {
                    model.onReload()
                }
                .help(
                    L(
                        "config_issues.reload.help",
                        "Re-runs the config load; fixed files "
                            + "clear their issues."
                    )
                )
            }
        }
        .padding(16)
        .frame(
            minWidth: 420,
            minHeight: 260,
            alignment: .topLeading
        )
    }

    private var header: some View {
        Label(
            L(
                "config_issues.header",
                "Parts of the configuration could not be "
                    + "loaded."
            ),
            systemImage: "exclamationmark.triangle.fill"
        )
        .font(.headline)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(
                L("config_issues.empty.title", "No config issues"),
                systemImage: "checkmark.circle"
            )
            .font(.headline)
            Text(
                L(
                    "config_issues.empty.body",
                    "The last configuration load completed "
                        + "cleanly."
                )
            )
            .font(.callout)
            .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ issue: ConfigIssue) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(issue.source)
                    .font(.system(.callout, design: .monospaced))
                    .bold()
                Text(ConfigIssueText.message(for: issue.kind))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Profile rows include delete and reveal actions (#246).
            if let name = issue.profileName {
                profileActions(
                    name,
                    deletable: issue.kind != .profileBroken(.newerFormat)
                )
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.orange.opacity(0.1))
        )
    }

    /// `deletable` false greys Delete: a newer build's profile is
    /// never deleted here, as its text says (#2324 ruling 2).
    private func profileActions(
        _ name: String,
        deletable: Bool
    ) -> some View {
        HStack(spacing: 8) {
            Button(
                L("config_issues.delete", "Delete…"),
                role: .destructive
            ) {
                confirmDelete(name)
            }
            .disabled(!deletable)
            Button(
                L("config_issues.reveal", "Reveal in Finder")
            ) {
                model.onRevealProfile(name)
            }
        }
        .controlSize(.small)
    }

    /// Prompts for confirmation before deleting a profile file.
    private func confirmDelete(_ name: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L(
            "config_issues.delete_confirm.title",
            "Delete “%1$@”?",
            name
        )
        alert.informativeText = L(
            "config_issues.delete_confirm.body",
            "This removes the profile file. It can't be undone."
        )
        alert.addButton(withTitle: L("config_issues.delete", "Delete…"))
        alert.addButton(withTitle: L("config_issues.cancel", "Cancel"))
        // Irreversible: Cancel is the default (HIG).
        if CancelDefault.runModal(alert) == .alertFirstButtonReturn {
            model.onDeleteProfile(name)
        }
    }
}
