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
    func slideReportsNothing() throws {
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
