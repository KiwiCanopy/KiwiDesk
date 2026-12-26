import KiwiDeskCore
import SwiftUI

/// The popup's content (#4305): the version, what to know before
/// updating, up to three highlights, and the window's own footer.
/// Header, *See all changes* and footer stay in place; the notes
/// between them scroll.
struct UpdatePopupView: View {
    let offer: UpdateOffer
    @ObservedObject var session: UpdateSession
    let seeAll: () -> Void
    /// Lays the notes out unscrolled, for the natural height.
    var measuring = false

    /// The most highlights the popup draws, newest first.
    static let highlights = 3
    static let inset: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if measuring {
                notes
            } else {
                ScrollView { notes }.moreBelowFade()
            }
            Button(action: seeAll) {
                Text(L("update.popup.see_all", "See all changes"))
                    .underline()
                    .font(.system(size: 12.5))
                    .foregroundStyle(SettingsTheme.ink)
            }
            .buttonStyle(.plain)
            .linkHover()
            .padding(.horizontal, Self.inset)
            .padding(.vertical, 12)
            UpdateWindowFooter(session: session, stacked: true)
        }
        .frame(width: UpdatePopupFrame.width)
        .updatePopupGround()
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 40, height: 40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    L(
                        "update.window.title",
                        "KiwiDesk %1$@ is available",
                        offer.version
                    )
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(SettingsTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                Text(
                    L(
                        "update.window.installed",
                        "You have %1$@",
                        offer.installed
                    )
                )
                .font(.system(size: 12))
                .foregroundStyle(SettingsTheme.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(Self.inset)
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let digest = offer.digest {
                if !digest.cautions.isEmpty {
                    UpdatePopupCautions(digest: digest)
                }
                if digest.spotlight.isEmpty {
                    Text(UpdateNotesMarkdown.text(digest.summary))
                        .font(.system(size: 13))
                        .lineSpacing(3)
                        .foregroundStyle(SettingsTheme.ink)
                        .lineLimit(4)
                } else {
                    ForEach(
                        Array(
                            digest.spotlight.prefix(Self.highlights)
                                .enumerated()
                        ),
                        id: \.offset
                    ) { _, entry in
                        UpdateSpotlightRow(
                            entry: entry,
                            tag: digest.tag(entry),
                            failed: false
                        )
                    }
                }
            } else {
                Text(UpdateNotesEnglish.noNotes)
                    .font(.system(size: 13))
                    .foregroundStyle(SettingsTheme.ink2)
            }
        }
        .padding(.horizontal, Self.inset)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tint(SettingsTheme.ink)
    }
}

/// "Before you update" for every version the update passes, never
/// cut, on the highlights' gold wash and edge.
private struct UpdatePopupCautions: View {
    let digest: UpdateNotesDigest

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(UpdateNotesEnglish.beforeYouUpdate)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(SettingsTheme.ink)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(digest.cautions, id: \.version) { caution in
                    UpdateNotesEntryText(
                        text: caution.text,
                        version: digest.spansVersions
                            ? caution.version : nil,
                        size: 12.5,
                        bulleted: false
                    )
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            shape.fill(
                SettingsTheme.highlight.opacity(
                    SettingsTheme.highlightWashOpacity
                )
            )
        )
        .overlay(shape.strokeBorder(SettingsTheme.highlight, lineWidth: 1))
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
    }
}

/// The popup while it checks: the window's words, in the popup's
/// place.
struct UpdatePopupCheckView: View {
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("update.window.checking", "Checking for updates…"))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SettingsTheme.ink)
                .accessibilityAddTraits(.isHeader)
            ProgressView().progressViewStyle(.linear)
            HStack {
                Spacer(minLength: 0)
                Button(L("update.window.cancel", "Cancel"), action: cancel)
                    .settingsActionButton()
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(UpdatePopupView.inset)
        .frame(width: UpdatePopupFrame.width)
        .updatePopupGround()
    }
}

extension View {
    /// The update window's opaque card, cut to the popup's corners.
    fileprivate func updatePopupGround() -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return updateWindowGround()
            .clipShape(shape)
            .overlay(shape.strokeBorder(SettingsTheme.hairline, lineWidth: 1))
    }
}
