import Foundation
import Testing

@testable import KiwiDeskCore

/// A setter's change report carries the leaf's effect (#3066 ruling
/// 1): the one verdict, on the leaf the write touched, and nothing
/// where the value takes effect as named.
@Suite("Setter effect in the change report", .serialized)
@MainActor
struct SettingEffectReportTests {
    /// A core whose Space Bar hides and whose shelf is Boxed.
    private func boxedCore() throws -> KiwiCore {
        let core = try KeepFixture.core()
        var settings = core.tiler.settings
        settings.spaceBarStyle.setVisibility(.hidden)
        settings.kiwishelf.backgroundStyle = .boxed
        core.tiler.settings = settings
        return core
    }

    private let revealID = "/settings/kiwishelf/reveal_style"

    @Test("Grow on a Boxed shelf reports no_plate playing as unfold")
    func growReportsTheEffect() throws {
        let core = try boxedCore()
        let response = KeepFixture.report(
            core,
            "kiwishelf.set_reveal_style",
            [.string("grow")]
        )
        #expect(response.isSuccess)
        let leaf = KeepFixture.leaf(response, revealID)
        #expect(leaf?.id == KeepPointer.string(EffectLeaf.revealStyle.path))
        #expect(
            leaf?.effect
                == SettingEffect(.noPlate, playsAs: .string("unfold"))
        )
    }

    @Test("a style that plays as named reports no effect")
    func fadeReportsNothing() throws {
        let core = try boxedCore()
        let response = KeepFixture.report(
            core,
            "kiwishelf.set_reveal_style",
            [.string("fade")]
        )
        let leaf = KeepFixture.leaf(response, revealID)
        #expect(leaf != nil)
        #expect(leaf?.effect == nil)
    }

    @Test("an unasked request carries no report, so no note")
    func unaskedCarriesNothing() throws {
        let core = try boxedCore()
        let response = core.answer(
            CommandRequest(
                command: "kiwishelf.set_reveal_style",
                args: [.string("grow")]
            )
        )
        #expect(response.changes == nil)
    }
}

/// Each covered visibility verb touches the leaf its probed pointer
/// names, and carries the effect there (#3066).
@Suite("Setter effect per visibility verb", .serialized)
@MainActor
struct SettingEffectVerbTests {
    /// Both bars on top, every bar Hidden, the Pocket on top.
    private func core(
        _ adjust: (inout TilingSettings) -> Void
    ) throws -> KiwiCore {
        let core = try KeepFixture.core()
        var settings = core.tiler.settings
        settings.spaceBarStyle.setEdge(.top)
        settings.appBarStyle.setEdge(.top)
        settings.setEveryBarVisibility(.hidden)
        settings.kiwishelf.pocketEdges.setEdge(.bottom)
        adjust(&settings)
        core.tiler.settings = settings
        return core
    }

    private let kept = SettingEffect(
        .besideAlwaysBar,
        playsAs: .string("always")
    )

    private func effect(
        _ core: KiwiCore,
        _ command: String,
        _ leaf: EffectLeaf
    ) -> SettingEffect? {
        let response = KeepFixture.report(
            core,
            command,
            [.string("auto")]
        )
        let id = KeepPointer.string(leaf.path)
        let touched = response.changes?.touched.first { $0.id == id }
        #expect(touched != nil, "\(command) touched no \(id)")
        return touched?.effect
    }

    @Test("the Space Bar's verb carries beside_always_bar")
    func spaceBar() throws {
        let core = try core {
            $0.setAppBarVisibility(.always, in: .scrolling)
        }
        #expect(
            effect(core, "space_bar.set_visibility", .spaceBarVisibility)
                == kept
        )
    }

    @Test("a screen-scoped write carries its screen's effect")
    func screenScoped() throws {
        let core = try core {
            $0.setAppBarVisibility(.always, in: .scrolling)
        }
        let response = KeepFixture.report(
            core,
            "space_bar.set_visibility",
            [.string("auto"), .string("1")]
        )
        #expect(response.isSuccess, "\(response.error ?? "")")
        let prefix = KeepPointer.string(
            EffectLeaf.spaceBarVisibility.screenPath ?? []
        )
        let leaf = KeepFixture.leaf(response, prefix + "/")
        #expect(leaf != nil, "no screen-scoped leaf touched")
        #expect(leaf?.effect == kept)
    }

    @Test("a layout's App Bar verb carries beside_always_bar")
    func appBar() throws {
        let core = try core { $0.spaceBarStyle.setVisibility(.always) }
        #expect(
            effect(
                core,
                "scroll.set_app_bar_visibility",
                .appBarVisibility(.scrolling)
            ) == kept
        )
    }

    @Test("the Pocket's verb carries bar_on_pocket_edge")
    func pocket() throws {
        let core = try core {
            $0.spaceBarStyle.setVisibility(.always)
            $0.kiwishelf.pocketEdges.setEdge(.top)
        }
        #expect(
            effect(
                core,
                "kiwishelf.set_pocket_visibility",
                .pocketVisibility
            )
                == SettingEffect(
                    .barOnPocketEdge,
                    playsAs: .string("always")
                )
        )
    }
}
