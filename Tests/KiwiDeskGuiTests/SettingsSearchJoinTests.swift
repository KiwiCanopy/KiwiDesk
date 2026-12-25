import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The census↔catalog join's silent failure shape (#277).
/// `SettingsSearchIndex.row(for:)` takes the FIRST catalog entry
/// carrying a census row's label key, so a second entry under
/// one key resolves every such row to the first declared, and
/// nothing else reds — `SettingsCatalogTests` holds id
/// uniqueness, and keys legitimately recur across instanced
/// drawers.
@Suite("Settings search join")
@MainActor
struct SettingsSearchJoinTests {
    /// No destination declares two catalog entries carrying one
    /// indexed census row's label key — the instanced drawers
    /// share `bars.style`, which no census row carries, so they
    /// pass; a second `drag.ghost.show` control would not.
    @Test("one census label key names at most one entry")
    func labelKeysJoinAtMostOneEntry() {
        var checked = 0
        for destination in SettingsDestination.allCases {
            let entries = SettingsCatalog.entries(of: destination)
            let keys = SettingKey.allCases.filter {
                $0.placement.area == destination.area
                    && SettingsSearchIndex.indexes($0, reach: .noDesktops)
            }
            for key in keys {
                guard case .key(let label) = key.text.label else {
                    continue
                }
                checked += 1
                let carriers = entries.filter {
                    $0.control.key == label
                }
                #expect(
                    carriers.count <= 1,
                    Comment(
                        rawValue:
                            "\(key.id) resolves onto the first of "
                            + carriers.map(\.control.id)
                            .joined(separator: ", ")
                    )
                )
            }
        }
        #expect(checked > 0)
    }

    /// Each behaviour card's switch row, by the card it sits on
    /// (#4152 ▸ Ruling 9). A further card joins this map.
    static let cardSwitches: [SettingKey: SettingsControl] = [
        .borders(.borderEnabled): SettingsCatalog.gapsAndBorders
            .focusBorder,
        .appRules(.floatAutomatically): SettingsCatalog.appRules
            .automaticList,
        .behaviour(.mouseHoverFocus): SettingsCatalog.mouseTrackpad
            .hoverFocus,
        .behaviour(.mouseFollowsFocus): SettingsCatalog.mouseTrackpad
            .followsFocus,
    ]

    /// A behaviour card's switch takes its card's title as its
    /// census label key, so its VoiceOver name, its search row and
    /// the card it lands on are one key.
    @Test("a card's switch is labelled by its card")
    func cardSwitchesTakeTheCardsKey() throws {
        pinEnglish()
        defer { LocalizationManager.shared.select(nil) }
        for (key, card) in Self.cardSwitches {
            let cardKey = try #require(card.key)
            #expect(
                key.text.label == .key(cardKey),
                Comment(rawValue: key.id)
            )
            let row = SettingsSearchIndex.rows(.noDesktops)
                .first { $0.key == key }
            #expect(
                row?.anchor.anchor != nil,
                Comment(rawValue: key.id)
            )
        }
    }

    /// An options row named for its one setting is one result, the
    /// setting's, which opens the row (#4152 ▸ lane 5a).
    @Test("an options row named for its one setting is one hit")
    func echoedDrawerIsOneHit() throws {
        pinEnglish()
        let controls = SettingsCatalog.mouseTrackpad
        let label = controls.hoverFocusOptions.children.hoverFocusDelay
        #expect(controls.hoverFocusOptions.control.text == label.text)
        let hits = SettingsSearchIndex.rows(.noDesktops).filter {
            $0.label == label.text
        }
        #expect(hits.count == 1)
        #expect(try #require(hits.first).anchor.anchor == label.id)
    }

    private func pinEnglish() {
        LocalizationManager.shared.select("en")
    }
}
