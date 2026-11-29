import KiwiDeskCore
import SwiftUI

/// Screens ▸ New screens (#3648): this Mac's default profile for the
/// connected screen count, which loads without asking where no
/// profile holds the screens, or Ask each time, which opens the New
/// Screen Setup window. Written at once, so the card carries the
/// live-setting note.
extension ScreensSection {
    @ViewBuilder func newScreensCard() -> some View {
        let count = model.connectedScreenCount
        if count > 0 {
            SettingsSection(
                SettingsCatalog.screens.newScreens,
                liveNote: LiveSettingNote.text
            ) {
                DropdownRow(
                    label: ScreensDefaultWords.label(count),
                    spokenValue: model.countDefault
                        ?? ScreensDefaultWords.ask,
                    help: ScreensDefaultWords.help
                ) {
                    Picker(
                        ScreensDefaultWords.label(count),
                        selection: Binding(
                            get: { model.countDefault },
                            set: { model.setCountDefault($0) }
                        )
                    ) {
                        Text(ScreensDefaultWords.ask)
                            .tag(String?.none)
                        Divider()
                        ForEach(model.countDefaultChoices, id: \.self) {
                            Text($0).tag(String?.some($0))
                        }
                    }
                } trailing: {
                    EmptyView()
                }
            }
        }
    }
}

/// The card's words (#3648 ▸ Sitting A copy, §6).
@MainActor
enum ScreensDefaultWords {
    static func label(_ count: Int) -> String {
        count == 1
            ? L(
                "screens.default_profile.one",
                "Default profile for 1 screen"
            )
            : L(
                "screens.default_profile.many",
                "Default profile for %1$d screens",
                count
            )
    }

    static var ask: String {
        L("screens.default_profile.ask", "Ask each time")
    }

    static var help: String {
        L(
            "screens.default_profile.help",
            "When you connect screens no profile holds, KiwiDesk loads "
                + "the default for that many screens without asking. "
                + "With Ask each time, it asks which profile to use. "
                + "Each Mac keeps its own defaults."
        )
    }
}

extension SettingsModel {
    /// How many screens are connected now.
    var connectedScreenCount: Int {
        core.state.workspaces.allDisplays.count
    }

    /// The profiles saved for the connected count, by name.
    var countDefaultChoices: [String] {
        let count = connectedScreenCount
        return profileSummaries.filter { $0.count == count }
            .map(\.name)
            .sorted {
                $0.localizedStandardCompare($1) == .orderedAscending
            }
    }

    /// This Mac's default for the connected count; nil asks.
    var countDefault: String? {
        let count = connectedScreenCount
        return profileSummaries.first {
            $0.count == count && $0.isDefault
        }?.name
    }

    /// Sets or clears this Mac's default for the connected count.
    func setCountDefault(_ name: String?) {
        do {
            try core.setDefaultProfile(name, count: connectedScreenCount)
        } catch {
            profileWarning = NewerFormatText.detail(error)
        }
        refreshProfiles()
    }
}
