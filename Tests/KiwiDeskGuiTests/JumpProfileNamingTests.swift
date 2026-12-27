import AppKit
import CoreGraphics
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// KiwiHub's Save as New Profile… (#2359 ruling 3): the Profile
/// line's last chip turns the field into a name field, pre-filled
/// with a free name; ↩ saves the live arrangement under the name
/// shown, made free so it never overwrites; Esc returns to picking.
@Suite("KiwiHub save as new profile")
@MainActor
struct JumpProfileNamingTests {
    final class Spoken { var lines: [String] = [] }

    private func model(
        profiles: [String] = ["Laptop", "Studio"],
        inert: String? = nil
    ) -> (JumpModel, Spoken) {
        let model = JumpModel(
            snapshot: JumpSnapshot(
                entries: [JumpListTests.row(1, "Mail", "Inbox")],
                here: "1",
                hereIcon: nil
            ),
            icons: [:],
            rowCap: 8,
            pointer: .zero
        )
        model.currentPointer = { .zero }
        model.loadView = {
            ViewPickList(
                layout: nil,
                kiwiVisionOn: false,
                items: JumpPanelController.items(
                    layout: nil,
                    profiles: (profiles.first, profiles, nil, []),
                    vision: (.off, []),
                    visionChord: nil,
                    lensChord: { _ in nil },
                    offersNewLens: true,
                    inert: inert
                )
            )
        }
        // Core's rule, over a fixed list of taken names.
        let taken = Set(profiles.map { $0.lowercased() })
        model.newProfileName = { typed in
            let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
            guard ProfileManager.isValidName(name) else { return nil }
            return taken.contains(name.lowercased()) ? name + "_1" : name
        }
        let spoken = Spoken()
        model.onAnnounce = { spoken.lines.append($0) }
        return (model, spoken)
    }

    private func startNaming(_ model: JumpModel) {
        model.setScope(.view)
        model.view?.select(.newProfile)
        model.handle(.pick(moveHere: false), repeated: false)
    }

    @Test("↩ on the chip names a profile, applying nothing")
    func pickStartsNaming() {
        LocalizationManager.shared.select("en")
        let (model, spoken) = model(profiles: ["Laptop", "New Profile"])
        var applied: [ViewPickList.Pick] = []
        model.onApplyView = { applied.append($0) }
        let selects = model.fieldSelectAllRequests
        startNaming(model)
        #expect(applied.isEmpty)
        // Pre-filled with a free name, selected for typing over.
        #expect(model.naming?.text == "New Profile_1")
        #expect(model.query == "New Profile_1")
        #expect(model.fieldSelectAllRequests == selects + 1)
        #expect(
            spoken.lines.last == ViewPickText.namingSpoken("New Profile_1")
        )
    }

    @Test("↩ saves the name shown, made free; Esc returns to picking")
    func saveAndCancel() {
        let (model, _) = model()
        var saved: [String] = []
        model.onSaveProfile = {
            saved.append($0)
            return true
        }
        startNaming(model)
        model.query = "Studio"
        // A taken name saves beside it, never over it.
        #expect(model.namingTarget == "Studio_1")
        model.handle(.pick(moveHere: false), repeated: false)
        #expect(saved == ["Studio_1"])
        model.handle(.escape, repeated: false)
        #expect(model.naming == nil)
        #expect(model.view != nil)
    }

    @Test("a name no profile can carry saves nothing, and says so")
    func invalidNameIsSpoken() {
        LocalizationManager.shared.select("en")
        let (model, spoken) = model()
        var saved: [String] = []
        model.onSaveProfile = {
            saved.append($0)
            return true
        }
        startNaming(model)
        // Trimmed before it is judged: " .x" is a dot-file.
        model.query = " .hidden"
        #expect(model.namingTarget == nil)
        model.handle(.pick(moveHere: false), repeated: false)
        #expect(saved.isEmpty)
        #expect(spoken.lines.last == ViewPickText.invalidName)
    }

    @Test("↩ held from the chip saves nothing until pressed again")
    func heldReturnSavesNothing() {
        let (model, _) = model()
        var saves = 0
        model.onSaveProfile = { _ in
            saves += 1
            return true
        }
        startNaming(model)
        model.handle(.pick(moveHere: false), repeated: true)
        #expect(saves == 0)
        #expect(model.isNaming)
        model.handle(.pick(moveHere: false), repeated: false)
        #expect(saves == 1)
    }

    @Test("a save that does not land keeps the field, saying so")
    func failedSaveStays() {
        LocalizationManager.shared.select("en")
        let (model, spoken) = model()
        model.onSaveProfile = { _ in false }
        startNaming(model)
        model.handle(.pick(moveHere: false), repeated: false)
        #expect(model.naming?.failed == true)
        #expect(spoken.lines.last == ViewPickText.saveFailed)
        // Typing clears the failure; so does a fresh naming.
        model.query = "Home"
        #expect(model.naming?.failed == false)
        model.handle(.pick(moveHere: false), repeated: false)
        model.handle(.escape, repeated: false)
        startNaming(model)
        #expect(model.naming?.failed == false)
    }

    @Test("⇥ ends the naming with the side")
    func scopeEndsNaming() {
        let (model, _) = model()
        startNaming(model)
        model.handle(.stepScope(forward: true), repeated: false)
        #expect(model.naming == nil)
        #expect(!model.isNaming)
    }

    @Test("a click while naming: the chip keeps it, another applies")
    func clicksWhileNaming() {
        let (model, _) = model()
        var applied: [ViewPickList.Pick] = []
        model.onApplyView = { applied.append($0) }
        startNaming(model)
        model.query = "Home"
        if let chip = model.view?.items(.profile).last {
            model.applyView(chip)
        }
        #expect(model.naming?.text == "Home")
        if let studio = model.view?.items(.profile)[1] {
            model.applyView(studio)
        }
        #expect(model.naming == nil)
        #expect(applied == [.profile("Studio")])
    }

    @Test("while naming the field keeps every key but ↩, Esc and ⇥")
    func keysReachTheField() {
        let left: UInt16 = 123
        let sKey: UInt16 = 1
        let one = UInt16(JumpKey.digitRows[0])
        let cases: [(UInt16, NSEvent.ModifierFlags)] = [
            (left, []), (left, [.shift]), (sKey, [.command]),
            (one, [.command]),
        ]
        for (code, flags) in cases {
            let key = JumpKey.of(
                keyCode: code,
                modifiers: flags,
                scope: .view,
                naming: true
            )
            #expect(key == nil)
        }
        #expect(
            JumpKey.of(
                keyCode: left,
                modifiers: [],
                scope: .view,
                naming: false
            )
                == .side(-1)
        )
        let save = JumpKey.of(
            keyCode: JumpKey.returnKey,
            modifiers: [],
            scope: .view,
            naming: true
        )
        #expect(save == .pick(moveHere: false))
    }

    @Test("the footer says ↩ saves and Esc goes back while naming")
    func footerWhileNaming() {
        LocalizationManager.shared.select("en")
        let footer = JumpFooter(scope: .view, naming: true)
        #expect(Array(footer.hints.prefix(2)) == ["↩ Save", "Esc Back"])
        #expect(footer.lit == [0, 2])
        // A held ⌘ lights no digit: none picks while naming.
        var held = footer
        held.modifiers = [.command]
        #expect(held.lit == [])
        let wiring = try? SourceScan.blankedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Jump/JumpPanelView+Footer.swift"
            )
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(wiring?.contains("naming:model.isNaming") == true)
    }

    @Test("the chip is last, no digit reaches it, and boot greys it")
    func chipPlacement() {
        let (model, _) = model()
        model.setScope(.view)
        let list = model.view
        let profiles = list?.items(.profile) ?? []
        #expect(profiles.last?.pick == .newProfile)
        #expect(list?.number(.profile, profiles.count - 1) == nil)
        let (booting, _) = self.model(inert: "KiwiDesk is starting")
        startNaming(booting)
        #expect(booting.naming == nil)
    }

    @Test("the panel saves the live arrangement under Core's name rule")
    func wiring() throws {
        func squashed(_ path: String) throws -> String {
            let url = SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(path)
            return SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            ).split(whereSeparator: \.isWhitespace).joined()
        }
        let core = try squashed(
            "Sources/KiwiDeskCore/App/KiwiCore+LayoutPicker.swift"
        )
        #expect(
            core.contains(
                "trywithUserMotion{_=trypersistProfile(named:name,"
                    + "modes:nil)}"
            )
        )
        let hub = try squashed(
            "Sources/KiwiDesk/Jump/JumpPanelController+View.swift"
        )
        #expect(
            hub.contains("self?.saveNewProfile(name)??false")
        )
        #expect(
            hub.contains("self?.core.profiles.newProfileName(typed:typed)")
        )
        // Settings asks the same rule.
        let settings = try squashed(
            "Sources/KiwiDesk/Settings/SettingsModel+Profiles.swift"
        )
        #expect(settings.contains("core.profiles.newProfileName(typed:name)"))
        let panel = try squashed(
            "Sources/KiwiDesk/Jump/JumpPanelController+Wiring.swift"
        )
        #expect(
            panel.contains(
                "panel.naming={[weakmodel]inmodel?.isNaming??false}"
            )
        )
        let field = try squashed("Sources/KiwiDesk/Jump/JumpPanelView.swift")
        #expect(field.contains("namingCaption"))
        #expect(field.contains(".accessibilityHint(namingLine??\"\")"))
        #expect(
            field.contains(
                ".onChange(of:model.fieldSelectAllRequests)"
                    + "{selectFieldText()}"
            )
        )
    }
}
