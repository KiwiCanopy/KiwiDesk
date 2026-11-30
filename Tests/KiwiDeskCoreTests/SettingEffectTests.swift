import Foundation
import Testing

@testable import KiwiDeskCore

/// A setter's note (#3066): Core's one verdict for the Show and
/// reveal family, judged on any screen in any layout, and its
/// pointers, read off the encoder.
@Suite("Setter effect verdict")
struct SettingEffectTests {
    /// Both bars on top, every App Bar Hidden, the Pocket at the
    /// bottom: nothing plays as another.
    private func apart() -> TilingSettings {
        var settings = TilingSettings()
        settings.spaceBarStyle.setEdge(.top)
        settings.appBarStyle.setEdge(.top)
        settings.spaceBarStyle.setVisibility(.hidden)
        for mode in LayoutMode.allCases {
            settings.setAppBarVisibility(.hidden, in: mode)
        }
        settings.kiwishelf.pocketEdges.setEdge(.bottom)
        settings.kiwishelf.pocketVisibility = .auto
        return settings
    }

    private let always = JSONValue.string("always")

    @Test("each leaf names one pointer the encoder writes")
    func pointersAreTheEncoders() {
        let paths = EffectLeaf.allCases.map(\.path)
        #expect(Set(paths).count == paths.count)
        let doc = TilingSettings().keepJSON
        for leaf in EffectLeaf.allCases {
            #expect(leaf.path.first == "settings", "\(leaf)")
            #expect(leaf.path.count > 1, "\(leaf)")
            #expect(EffectLeaf.at(leaf.path) == leaf)
            let rest = Array(leaf.path.dropFirst())
            #expect(
                doc.flatMap { KeepPointer.value(at: rest, in: $0) }
                    != nil,
                "\(leaf)"
            )
        }
    }

    @Test("each probe writes its leaf alone, on a screen too")
    func probeTouchesOneLeaf() {
        for leaf in EffectLeaf.allCases {
            #expect(EffectLeaf.probe(leaf, on: nil).count == 1, "\(leaf)")
            guard let scoped = leaf.screenPath else { continue }
            #expect(
                EffectLeaf.probe(leaf, on: EffectLeaf.probeScreen).count
                    == 1,
                "\(leaf) on a screen"
            )
            let path = scoped + ["2"]
            #expect(EffectLeaf.onScreen(path)?.leaf == leaf)
            #expect(EffectLeaf.onScreen(path)?.screen == "2")
        }
        #expect(EffectLeaf.spaceBarVisibility.screenPath != nil)
        #expect(EffectLeaf.revealStyle.screenPath == nil)
    }

    @Test("a screen's own Auto is judged on that screen")
    func screenScoped() {
        var settings = apart()
        settings.setAppBarVisibility(.always, in: .scrolling)
        settings.spaceBarStyle.setVisibility(.always)
        settings.spaceBarStyle.setVisibility(.auto, on: "2")
        let path =
            (EffectLeaf.spaceBarVisibility.screenPath ?? []) + ["2"]
        #expect(
            settings.effect(at: path)
                == SettingEffect(.besideAlwaysBar, playsAs: always)
        )
        // Another edge on that screen keeps it apart.
        settings.appBarStyle.setEdge(.left)
        #expect(settings.effect(at: path) == nil)
    }

    @Test("an Auto bar beside an Always one plays as Always")
    func besideAlways() {
        var settings = apart()
        #expect(settings.effect(of: .spaceBarVisibility) == nil)
        settings.spaceBarStyle.setVisibility(.auto)
        settings.setAppBarVisibility(.always, in: .scrolling)
        #expect(
            settings.effect(of: .spaceBarVisibility)
                == SettingEffect(.besideAlwaysBar, playsAs: always)
        )
        // Another edge keeps it apart.
        settings.appBarStyle.setEdge(.left)
        #expect(settings.effect(of: .spaceBarVisibility) == nil)
    }

    @Test("another screen's own Always bar notes the bar's value")
    func anyScreenDecides() {
        var settings = apart()
        settings.spaceBarStyle.setVisibility(.auto)
        #expect(settings.effect(of: .spaceBarVisibility) == nil)
        // Only screen 2's own App Bar is Always.
        settings.scrolling.appBar.setVisibility(.always, on: "2")
        #expect(
            settings.effect(of: .spaceBarVisibility)
                == SettingEffect(.besideAlwaysBar, playsAs: always)
        )
    }

    @Test("another screen's own Always Space Bar notes the App Bar")
    func anyScreenDecidesForTheAppBar() {
        var settings = apart()
        settings.setAppBarVisibility(.auto, in: .scrolling)
        #expect(settings.effect(of: .appBarVisibility(.scrolling)) == nil)
        settings.spaceBarStyle.setVisibility(.always, on: "2")
        #expect(
            settings.effect(of: .appBarVisibility(.scrolling))
                == SettingEffect(.besideAlwaysBar, playsAs: always)
        )
    }

    @Test("the App Bar's note is its own layout's")
    func appBarPerLayout() {
        var settings = apart()
        settings.spaceBarStyle.setVisibility(.always)
        settings.setAppBarVisibility(.auto, in: .scrolling)
        #expect(
            settings.effect(of: .appBarVisibility(.scrolling))
                == SettingEffect(.besideAlwaysBar, playsAs: always)
        )
        #expect(settings.effect(of: .appBarVisibility(.monocle)) == nil)
    }

    @Test("an Auto Pocket on a shown bar's edge plays as Always")
    func pocketBesideBar() {
        var settings = apart()
        settings.spaceBarStyle.setVisibility(.always)
        #expect(settings.effect(of: .pocketVisibility) == nil)
        settings.kiwishelf.pocketEdges.setEdge(.top)
        #expect(
            settings.effect(of: .pocketVisibility)
                == SettingEffect(.barOnPocketEdge, playsAs: always)
        )
        settings.kiwishelf.pocketVisibility = .always
        #expect(settings.effect(of: .pocketVisibility) == nil)
    }

    @Test("a bar whose own value is not Auto carries no note")
    func ownValueDecides() {
        var settings = apart()
        settings.setAppBarVisibility(.always, in: .scrolling)
        settings.spaceBarStyle.setVisibility(.always)
        // A screen's own Auto beside the Always App Bar.
        settings.spaceBarStyle.setVisibility(.auto, on: "1")
        #expect(settings.effect(of: .spaceBarVisibility) == nil)
        settings.spaceBarStyle.visibility = .auto
        #expect(settings.effect(of: .spaceBarVisibility) != nil)
    }

    @Test("a reveal while no bar hides has no effect")
    func noBarHides() {
        var settings = apart()
        settings.setEveryBarVisibility(.always)
        #expect(
            settings.effect(of: .revealStyle)
                == SettingEffect(.noBarHides)
        )
        settings.spaceBarStyle.setVisibility(.hidden)
        #expect(settings.effect(of: .revealStyle) == nil)
    }

    @Test("Grow on a Boxed shelf plays as Unfold")
    func growOnBoxed() {
        var settings = apart()
        settings.kiwishelf.revealStyle = .grow
        #expect(settings.effect(of: .revealStyle) == nil)
        settings.kiwishelf.backgroundStyle = .boxed
        #expect(
            settings.effect(of: .revealStyle)
                == SettingEffect(
                    .noPlate,
                    playsAs: .string(KiwiShelf.RevealStyle.unfold.rawValue)
                )
        )
    }

    @Test("a covered pointer answers through effect(at:)")
    func atPointer() {
        var settings = apart()
        settings.setEveryBarVisibility(.always)
        #expect(
            settings.effect(at: EffectLeaf.revealStyle.path)?.reason
                == .noBarHides
        )
        #expect(settings.effect(at: ["settings", "border", "width"]) == nil)
    }
}
