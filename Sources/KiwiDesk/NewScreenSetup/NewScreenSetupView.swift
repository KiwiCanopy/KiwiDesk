import AppKit
import KiwiDeskCore
import SwiftUI

/// The New Screen Setup window's content (#3648 ▸ Sitting A copy,
/// revision 2): the header, the Profile row above the picture of
/// that profile's numbers, the choices, the checkbox and the footer.
/// Each text takes its own `SettingsTheme` ink (#3734).
struct NewScreenSetupView: View {
    @ObservedObject var model: NewScreenSetupModel
    static let width: CGFloat = 540

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                header
                profileRow
                NewScreenSetupPicture(model: model)
                if !model.isBound {
                    NewScreenSetupChoices(model: model)
                    Toggle(
                        NewScreenSetupWords.alwaysUse(
                            model.alwaysUseName,
                            count: model.screenCount
                        ),
                        isOn: $model.alwaysUse
                    )
                    .toggleStyle(.checkbox)
                }
            }
            .padding(.top, 4)
            .padding(.horizontal, UpdateWindowMetrics.inset)
            .padding(.bottom, 18)
            NewScreenSetupFooter(model: model)
        }
        .frame(width: Self.width)
        .updateWindowGround()
        .alert(
            model.failure?.title ?? "",
            isPresented: Binding(
                get: { model.failure != nil },
                set: { if !$0 { model.dismissFailure() } }
            )
        ) {
            Button(L("general.sync.ok", "OK")) { model.dismissFailure() }
        } message: {
            Text(model.failure?.message ?? "")
        }
        .alert(
            L("footer.save_as_new.title", "Save as new profile"),
            isPresented: $model.naming
        ) {
            TextField(
                L("footer.profile_name", "Profile name"),
                text: $model.newName
            )
            Button(L("footer.save", "Save"), action: model.confirmName)
                .disabled(model.newName.trimmed.isEmpty)
            Button(L("footer.cancel", "Cancel"), role: .cancel) {
                model.newName = ""
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(NewScreenSetupWords.headline(model.screenCount))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(SettingsTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if model.screenCount > 1 {
                    Text(NewScreenSetupWords.subline)
                        .font(.system(size: 13))
                        .foregroundStyle(SettingsTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(
                        NewScreenSetupWords.status(
                            model.ask,
                            change: model.change
                        )
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    HelpButton(explanation: NewScreenSetupWords.help)
                }
            }
            Spacer(minLength: 0)
        }
    }

    /// Every profile and the Standard Spaces in one pop-up, greyed
    /// under New with a profile picked; a bound ask names its
    /// profile. The Standard line follows while the Standard is
    /// picked (#3644 ▸ previews ruling 7).
    private var profileRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            profileMenu
            if model.picked == nil {
                Text(NewScreenSetupWords.standardLine(model.screenCount))
                    .font(.callout)
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var profileMenu: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(NewScreenSetupWords.profileLabel)
                .foregroundStyle(SettingsTheme.ink2)
            if model.profiles.isEmpty || model.isBound {
                Text(model.picked ?? NewScreenSetupWords.standard)
                    .fontWeight(.semibold)
                    .foregroundStyle(SettingsTheme.ink)
            } else {
                UpdatePopUp(
                    label: NewScreenSetupWords.profileLabel,
                    selection: Binding(
                        get: { model.picked },
                        set: { model.pick($0) }
                    ),
                    options: profileOptions,
                    setsLastApart: true
                )
                .disabled(!model.picksProfile)
            }
            Spacer(minLength: 0)
        }
    }

    private var profileOptions: [(title: String, value: String?)] {
        model.profiles.map { ($0, String?.some($0)) }
            + [(NewScreenSetupWords.standard, String?.none)]
    }
}

/// Use · Copy… · New profile from Standard…, each with its caption,
/// as a native radio group (#3734); New alone, where no same-count
/// profile exists, as its words.
struct NewScreenSetupChoices: View {
    @ObservedObject var model: NewScreenSetupModel

    @ViewBuilder var body: some View {
        // One choice is no choice: its words, with no radio. New
        // alone is one sentence naming the button it takes (#3644).
        if model.choices == [.new] {
            Text(NewScreenSetupWords.newOnly(model.screenCount))
                .foregroundStyle(SettingsTheme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        } else if model.choices.count == 1, let only = model.choices.first {
            option(only)
        } else {
            group
        }
    }

    private var group: some View {
        Picker(
            selection: Binding(
                get: { model.choice },
                set: { model.choose($0) }
            )
        ) {
            ForEach(model.choices, id: \.self) { choice in
                option(choice).tag(choice)
            }
        } label: {
            EmptyView()
        }
        .pickerStyle(.radioGroup)
        .labelsHidden()
    }

    private func option(
        _ choice: NewScreenSetupModel.Choice
    ) -> some View {
        let (title, caption) = words(choice)
        return VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(SettingsTheme.ink)
            Text(caption)
                .font(.callout)
                .foregroundStyle(SettingsTheme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 6)
    }

    private func words(
        _ choice: NewScreenSetupModel.Choice
    ) -> (String, String) {
        let name = model.picked ?? ""
        switch choice {
        case .use:
            return (
                NewScreenSetupWords.useOption(name),
                NewScreenSetupWords.useCaption(
                    name,
                    stored: model.storesArrangement
                )
            )
        case .copy:
            return (
                NewScreenSetupWords.copyOption(name),
                NewScreenSetupWords.copyCaption(name)
            )
        case .new:
            return (
                NewScreenSetupWords.newOption,
                NewScreenSetupWords.newCaption(model.screenCount)
            )
        }
    }
}

/// Later and the primary. Return is unbound, so typing while
/// docking picks nothing; Escape is Later (#3648).
struct NewScreenSetupFooter: View {
    @ObservedObject var model: NewScreenSetupModel

    var body: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)
            Button(NewScreenSetupWords.later, action: model.later)
                .settingsActionButton()
                .keyboardShortcut(.cancelAction)
                .help(NewScreenSetupWords.laterHelp(model.ask.suggested))
            Button(primaryTitle, action: model.primary)
                .kiwiProminentButton()
                .disabled(model.choice != .new && model.picked == nil)
        }
        .updateFooterBar()
    }

    private var primaryTitle: String {
        switch model.choice {
        case .use: NewScreenSetupWords.useButton
        case .copy: NewScreenSetupWords.copyButton
        case .new: NewScreenSetupWords.newButton
        }
    }
}
