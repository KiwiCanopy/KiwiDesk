import KiwiDeskCore
import SwiftUI

/// Home's lower half (#1536): the community and support links, then
/// one footer line — mark, name, version, update state, the tour's
/// replay door (#1754) and About. A
/// quiet strip below the card grid: no container, no rule, marks in
/// secondary ink, so the grid stays the page's only object.
struct HomeSupportStrip: View {
    @ObservedObject var model: SettingsModel
    @Environment(\.openAbout) private var openAbout

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HomeGroupHeading(
                    L("home.support.heading", "Community & Support")
                )
                // Three even columns, stacked once they do not fit
                // (#2777 ruling 13).
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 20) { supportLinks }
                    VStack(alignment: .leading, spacing: 12) { supportLinks }
                }
            }
            // The links follow the last group at the group spacing;
            // only the footer line takes the leftover height.
            Spacer(minLength: 20)
            footer
        }
    }

    /// The three ways out of the app, each with its mark.
    @ViewBuilder private var supportLinks: some View {
        SupportLinkRow(
            mark: BrandAssets.markDiscord,
            title: L(
                "home.support.discord",
                "Join the Discord server"
            ),
            caption: discordCaption,
            url: SupportLinks.discord
        )
        SupportLinkRow(
            mark: BrandAssets.markGitHub,
            title: L("home.support.github", "View on GitHub"),
            caption: gitHubCaption,
            url: SupportLinks.gitHub
        )
        SupportLinkRow(
            mark: BrandAssets.markKofi,
            title: L("home.support.kofi", "Support KiwiDesk"),
            caption: koFiCaption,
            url: SupportLinks.koFi
        )
    }

    // Hoisted out of `body`: a `+`-joined literal inside a builder
    // is the type-checker shape gui-swiftui.md warns about.
    private var discordCaption: String {
        L(
            "home.support.discord.caption",
            "Questions, ideas and polls — the discussions that "
                + "shape KiwiDesk."
        )
    }

    private var gitHubCaption: String {
        L(
            "home.support.github.caption",
            "Feature requests, bug reports, source code."
        )
    }

    private var koFiCaption: String {
        L(
            "home.support.kofi.caption",
            "A one-time tip or monthly support, via Ko-fi."
        )
    }

    /// One line while it fits; below that the links wrap to a
    /// second, trailing line — a narrow window sheds no control
    /// (gui-layout.md ▸ Responsive width).
    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                identity
                Spacer(minLength: 8)
                links
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) { identity }
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    links
                }
            }
        }
    }

    /// Mark, name, version and update state.
    @ViewBuilder private var identity: some View {
        Group {
            if let mark = BrandAssets.appMark {
                Image(nsImage: mark)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
            }
            Text(L("general.about.app_name", "KiwiDesk"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(SettingsTheme.ink)
            Text(L("general.version", "v%1$@", KiwiDeskVersion.semantic))
                .font(.system(size: 12))
                .foregroundStyle(SettingsTheme.ink3)
                .textSelection(.enabled)
            Text("·")
                .font(.system(size: 12))
                .foregroundStyle(SettingsTheme.ink3)
                .accessibilityHidden(true)
            UpdateStateRow(
                store: model.updater.updates,
                check: { model.updater.checkForUpdates() }
            )
        }
    }

    /// What's new beside the version it describes (#2308), the
    /// tour's permanent door (#1754), the bug form's one door
    /// (#3214), then About.
    @ViewBuilder private var links: some View {
        Group {
            Button(action: { model.updater.whatsNew?.browse() }) {
                Text(L("home.footer.whats_new", "What's new")).underline()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .linkHover()
            .searchAnchored(SettingsCatalog.general.whatsNew)
            .disabled(model.updater.whatsNew == nil)
            separator
            Button(action: { model.onShowTour() }) {
                Text(L("home.footer.tour", "Show me around")).underline()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .linkHover()
            .searchAnchored(SettingsCatalog.general.tour)
            separator
            Button(action: { Task { await model.reportProblem() } }) {
                Text(L("home.footer.report", "Report a problem"))
                    .underline()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .linkHover()
            .disabled(model.isExportingLog)
            separator
            Button(action: openAbout) {
                Text(L("home.footer.about", "About KiwiDesk")).underline()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .linkHover()
            .searchAnchored(SettingsCatalog.general.about)
        }
    }

    private var separator: some View {
        Text("·")
            .font(.system(size: 12))
            .foregroundStyle(SettingsTheme.ink3)
            .accessibilityHidden(true)
    }
}

/// The footer's About action, handed down by the shell that hosts
/// the sheet (`SheetPresentationSeamTests`).
struct OpenAboutKey: EnvironmentKey {
    static let defaultValue: @MainActor () -> Void = {}
}

extension EnvironmentValues {
    var openAbout: @MainActor () -> Void {
        get { self[OpenAboutKey.self] }
        set { self[OpenAboutKey.self] = newValue }
    }
}

/// The strip's group heading: small monospaced capitals.
struct HomeGroupHeading: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(
                .system(
                    size: 10,
                    weight: .semibold,
                    design: .monospaced
                )
            )
            .tracking(1.3)
            .foregroundStyle(SettingsTheme.groupHeading)
            .textCase(.uppercase)
            .accessibilityAddTraits(.isHeader)
    }
}
