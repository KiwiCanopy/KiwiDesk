import Foundation
import Testing

@testable import KiwiDesk

/// ⌘Q, ⌘H and ⌘W from the panel to Core (#3951): the controller's
/// doors, the keyboard taken back before the panel would close, and
/// the footer and rows reading what the model says. A model test
/// replaces the doors, so only this sees them.
@Suite("KiwiHub quit, hide and close wiring (#3951)")
struct JumpActWiringTests {
    private func squashed(_ file: String) throws -> String {
        try SourceScan.blankedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent("Sources/KiwiDesk/Jump/\(file)")
        ).split(whereSeparator: \.isWhitespace).joined()
    }

    @Test("each act reaches its own Core door, and is then watched")
    func doors() throws {
        let source =
            try squashed("JumpActDoors.swift")
            + squashed("JumpPanelController+Act.swift")
        for needle in [
            "case.quit:core?.jumpQuit(target)",
            "case.hide:core?.jumpHide(target)",
            "case.close:core?.jumpClose(target){refused(.noCloseButton)}",
            "case.minimize:core?.jumpMinimize(target)"
                + "{refused(.noMinimizeButton)}}ran()",
            "core?.jumpActStands($0,on:$1)",
            "core?.jumpActRefusal($0,on:$1)",
            "core?.jumpActLanded($0,on:$1)",
            "model.actDoors=.core(core){",
            "{self?.actWatch.start(model)}",
            "core.jumpSnapshot(on:hubArea)",
        ] {
            #expect(source.contains(needle), "\(needle)")
        }
        #expect(
            try squashed("JumpPanelController+Apps.swift")
                .contains("wireActs(model)")
        )
    }

    @Test("a lost keyboard is asked of the press before it closes")
    func keyboardComesBack() throws {
        let delegate = try squashed(
            "JumpPanelController+WindowDelegate.swift"
        )
        #expect(delegate.contains("{iftakesKeysBack(){return}"))
        let act = try squashed("JumpPanelController+Act.swift")
        #expect(act.contains("JumpActWatch.takesKeysBack(model)"))
        let watch = try squashed("JumpActWatch.swift")
        #expect(
            watch.contains(
                "NSEvent.pressedMouseButtons==0,!clickedJustNow"
            )
        )
        #expect(
            watch.contains("doors.refusal(.quit,$0.target)==.notOpen")
        )
        // What was let go meanwhile is read afresh.
        #expect(
            delegate.contains("noteModifiers(NSEvent.modifierFlags)")
        )
        #expect(act.contains("handBack.present(panel)"))
    }

    @Test("rows and footer draw what is still there")
    func drawn() throws {
        let list = try squashed("JumpModel+DrawnRows.swift")
        #expect(list.contains("acts.stuck(on:JumpActTarget(entry))"))
        #expect(list.contains("acts.stuck(on:.app(app.app.bundleID))"))
        let footer = try squashed("JumpPanelView+Footer.swift")
        #expect(footer.contains("acts:model.footerActs"))
        #expect(footer.contains("notice:model.acts.notice"))
        let chrome = try squashed("JumpPanelChrome.swift")
        #expect(chrome.contains("elseifletnotice{Text(notice)"))
        #expect(
            chrome.contains("elseifletline=commandLine{commandFitted(line)")
        )
    }
}
