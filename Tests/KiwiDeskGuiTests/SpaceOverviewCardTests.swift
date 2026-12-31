import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk

@Suite("The Space overview's card and options (#4528)")
@MainActor
struct SpaceOverviewCardTests {
    private func makeModel(managed: Bool = true) -> SettingsModel {
        LocalizationManager.shared.select("en")
        let model = makeTestModel(core: makeTestCore())
        model.guiManaged = managed
        return model
    }

    @Test("each row writes its own value, and nothing under init.lua")
    func writes() {
        let model = makeModel()
        model.setSpaceOverviewNames(false)
        #expect(!model.appWide.spaceOverviewShowNames)
        #expect(model.appWide.spaceOverviewScreens == .all)
        model.setSpaceOverviewScreens(.pointer)
        #expect(model.appWide.spaceOverviewScreens == .pointer)

        let owned = makeModel(managed: false)
        owned.setSpaceOverviewNames(false)
        owned.setSpaceOverviewScreens(.pointer)
        #expect(owned.appWide.spaceOverviewShowNames)
        #expect(owned.appWide.spaceOverviewScreens == .all)
    }

    @Test("the foot line places its link")
    func foot() {
        LocalizationManager.shared.select("en")
        #expect(
            SpaceOverviewCardWords.foot.contains(CrossReferenceRow.linkSlot)
        )
        #expect(
            SpaceOverviewCardWords.footLink
                == "Shortcuts ▸ Show & hide ▸ KiwiDesk"
        )
    }

    @Test("the options follow the stored values")
    func options() {
        var settings = AppWideSettings()
        #expect(SpaceOverviewOptions(settings) == SpaceOverviewOptions())
        settings.spaceOverviewSize = .points(300)
        settings.spaceOverviewShowNames = false
        settings.spaceOverviewScreens = .pointer
        let options = SpaceOverviewOptions(settings)
        #expect(options.height(on: 900) == 300)
        #expect(options.gap == SpaceOverviewGeometry.plainGap)
        #expect(options.screens == .pointer)
    }

    @Test("only the pointer's screen, or the main one where it is on none")
    func covered() {
        func screen(_ id: UInt32, here: Bool) -> DesktopOverview.Screen {
            DesktopOverview.Screen(
                display: DisplayID(id),
                name: "\(id)",
                isMain: id == 1,
                isHere: here,
                spaces: []
            )
        }
        var options = SpaceOverviewOptions()
        let desk = [screen(1, here: false), screen(2, here: true)]
        #expect(options.covered(desk).count == 2)
        options.screens = .pointer
        #expect(options.covered(desk).map(\.display) == [DisplayID(2)])
        let off = [screen(2, here: false), screen(1, here: false)]
        #expect(options.covered(off).map(\.display) == [DisplayID(1)])
        #expect(options.covered([]).isEmpty)
    }
}
