import KiwiDeskCore
import SwiftUI

/// The floating save pill for pending changes
/// (#678, #68 §3.12, #82).
/// Excluded from grey-don't-hide rule (`GreyOutHidingTests`;
/// Owner 2026-08-09, 2026-08-10).
struct SettingsFooter: View {
    @ObservedObject var model: SettingsModel
    @State var namingNewProfile = false
    @State var newProfileName = ""
    @State var namingProfileCopy = false
    @State var profileCopyName = ""
    /// Unsaved changes popover state (owner 2026-08-10).
    @State var unsavedPopoverShown = false
    /// The column the pill is centred in (`SavePillFit`).
    @State var column: CGFloat?
    /// Delayed VoiceOver appearance announcement (#812).
    @State private var pendingAnnouncement: DispatchWorkItem?

    /// VoiceOver announcement delay before speaking (#812).
    static let announceDelay: TimeInterval = 1.2

    /// Anything that gives a verb meaning. The creation offer on
    /// a fully clean setup deliberately does NOT summon the pill —
    /// creation lives in Profiles; the pill narrates a draft.
    /// The drift half is the header's own predicate (#1197), so
    /// the pill never claims what no surface itemises; a live
    /// change not saved has its rows too (#2262).
    private var hasWork: Bool {
        model.isDirty || model.liveDrift || model.liveUnsaved
    }

    var body: some View {
        VStack(spacing: 0) {
            // The column's width, measured clear of the pill's own.
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: 0)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: {
                    column = $0
                }
            if hasWork {
                pill
                    .padding(.horizontal, SavePillFit.air)
                    .transition(
                        .opacity.combined(
                            with: .move(edge: .bottom)
                        )
                    )
            }
        }
        // Announce ONCE as the pill appears, never the count
        // (owner ruling, #812 session 2) — the pill is last in
        // reading order, so an editing VoiceOver user would never
        // learn a Save is pending. Delayed: posted in the same
        // instant as the control's own value it was dropped on
        // device. The flip to false cancels the pending post so
        // it cannot land on a clean tree.
        .onChange(of: hasWork) { _, now in
            pendingAnnouncement?.cancel()
            guard now else { return }
            let sentence = appearanceSentence
            let work = DispatchWorkItem {
                AccessibilityNotification.Announcement(sentence)
                    .post()
            }
            pendingAnnouncement = work
            DispatchQueue.main.asyncAfter(
                deadline: .now() + Self.announceDelay,
                execute: work
            )
        }
        // The primary Save that needs a name (#2049).
        .onChange(of: model.newProfileNamingRequested) { _, asked in
            guard asked else { return }
            model.newProfileNamingRequested = false
            // A stored Starter's Save names a copy (#3644).
            if model.editingStarter {
                namingProfileCopy = true
                return
            }
            prefillNewProfileName()
            namingNewProfile = true
        }
        // A leave waiting on the prompt settles on its dismissal,
        // however it went — a button, a quit ending the sheet, or
        // this footer torn down by a width-class flip.
        .onChange(of: namingNewProfile) { was, now in
            if was && !now { model.namingEnded() }
        }
        .onChange(of: namingProfileCopy) { was, now in
            if was && !now { model.namingEnded() }
        }
        .onDisappear {
            if namingNewProfile || namingProfileCopy {
                model.namingEnded()
            }
        }
        .alert(
            saveAsNewTitle,
            isPresented: $namingNewProfile
        ) {
            TextField(
                L("footer.profile_name", "Profile name"),
                text: $newProfileName
            )
            // Interpolated as verb in de/ja/ko frames
            // (localization audit, 2026-08-29).
            Button(L("footer.save", "Save")) {
                model.saveAsNewProfile(named: newProfileName)
                newProfileName = ""
            }
            .disabled(newProfileName.trimmed.isEmpty)
            Button(L("footer.cancel", "Cancel"), role: .cancel) {
                newProfileName = ""
            }
        } message: {
            Text(saveAsNewMessage)
        }
        .alert(
            L("footer.save_copy_as.title", "Save as new profile"),
            isPresented: $namingProfileCopy
        ) {
            TextField(
                L("footer.profile_name", "Profile name"),
                text: $profileCopyName
            )
            Button(L("footer.save_copy", "Save copy")) {
                model.saveEditedProfileCopy(
                    named: profileCopyName
                )
                profileCopyName = ""
            }
            .disabled(profileCopyName.trimmed.isEmpty)
            Button(L("footer.cancel", "Cancel"), role: .cancel) {
                profileCopyName = ""
            }
        } message: {
            Text(saveCopyMessage)
        }
    }

    private var verbs: some View {
        SavePillLayout {
            leadingReadout
            SettingsTheme.savePillInk.opacity(0.4)
            actions
        }
        .font(.callout)
    }

    /// Whole at every width (`SavePillFitTests`).
    var actions: some View {
        HStack(spacing: SavePillLayout.spacing) {
            Button(L("footer.revert", "Revert")) {
                model.revertAll()
            }
            .buttonStyle(.plain)
            .foregroundStyle(
                SettingsTheme.savePillInk.opacity(0.8)
            )
            .pillHoverWash()
            .disabled(!model.isDirty && !model.liveUnsaved)
            copySlot
            primarySlot
        }
        .lineLimit(1)
        .fixedSize()
    }

    private var pill: some View {
        verbs
            .padding(.leading, SavePillFit.leading)
            .padding(.trailing, SavePillFit.trailing)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(
                    cornerRadius: SettingsTheme.cardRadius
                )
                .fill(SettingsTheme.savePill)
                .shadow(
                    color: SettingsTheme.savePill.opacity(0.45),
                    radius: 17,
                    y: 7
                )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: SettingsTheme.cardRadius
                )
                .strokeBorder(
                    SettingsTheme.planeRing,
                    lineWidth: 1
                )
            )
    }

    /// On the Starter the prompt names the user's first profile
    /// (#3644 ▸ newcomers ruling 5).
    private var saveAsNewTitle: String {
        model.starterLoaded
            ? L("footer.name_your_profile", "Name your profile")
            : L("footer.save_as_new.title", "Save as new profile")
    }

    private var saveAsNewMessage: String {
        L(
            "footer.save_as_new.message",
            "The new profile carries your edits and the "
                + "connected screen setup. A layout you "
                + "switched from the menu stays temporary."
        )
    }

    private var saveCopyMessage: String {
        L(
            "footer.save_copy_as.message",
            "Duplicates \u{201C}%1$@\u{201D} with your "
                + "pending edits and shortcut overrides; the copy "
                + "takes a screen setup the first time you load "
                + "it. The copy becomes the edit target; the "
                + "running layout is not changed.",
            model.editingProfile ?? ""
        )
    }
}
