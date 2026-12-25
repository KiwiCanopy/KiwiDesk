import Foundation
import Testing

/// Where the shell mounts the motion between the roots, and what
/// each part of it reads (#4152 ▸ Ruling 7). Source needles: they
/// hold the wiring, never that a frame moves.
@Suite("Shell motion wiring")
struct ShellMotionWiringTests {
    private func source(_ path: String) throws -> String {
        let file = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings/" + path)
        return try SourceScan.strippedSource(at: file)
            .filter { !$0.isWhitespace }
    }

    /// Each root leaves in both zones with one transition, and the
    /// zones refuse the animation the switch's press brings, or the
    /// header's height would travel on a click and not on a link.
    @Test("the shell mounts the roots' motion on the root alone")
    func shellMountsTheMotion() throws {
        let shell = try source("SettingsView.swift")
        for root in ["simple", "advanced"] {
            #expect(
                shell.occurrences(
                    of: ".shellRoot(.\(root))"
                ) == 2,
                "\(root)"
            )
        }
        for needle in [
            ".transition(ShellSidebarTransition(span:span))",
            ".environment(\\.rootArrival,model.rootArrival)",
            "model.showsSimple?.simple:.advanced",
            "SettingsHeaderBar(model:model,root:.simple).arrivalStep(0)",
            "SettingsHeaderBar(model:model,root:.advanced).arrivalStep(0)",
        ] {
            #expect(shell.contains(needle), "\(needle)")
        }
        #expect(shell.occurrences(of: "banners.arrivalStep(0)") == 2)
        #expect(!shell.contains(".animation("))
        let chrome = try source("SettingsView+Chrome.swift")
        // Under the switch, whose highlight glides on its press.
        #expect(
            try source("SettingsShellHeader.swift").contains(
                ".frame(height:1)}.animation(nil,value:branch)"
                    + ".overlay(alignment:.topTrailing){rootSwitch}"
            )
        )
        // The pill moves with the sidebar, inside the zone's refusal.
        #expect(
            chrome.contains(
                ".padding(.leading,inset).animation("
                    + "reduceMotion?nil:pillShift,value:shellBranch)}"
                    + ".animation(nil,value:shellBranch)"
            )
        )
        // Simple's items are the column's, and Shortcuts' lazy page
        // is one block.
        #expect(
            try source("SimpleScreen.swift")
                .contains("ArrivalColumn(spacing:20){SimpleKiwiHubKeys(")
        )
        #expect(
            try source("Sections/ShortcutsSection.swift")
                .contains(
                    "page(expander,filter:filter,proxy:proxy)}"
                        + ".arrivalStep(0)"
                )
        )
    }

    /// The steps read the arriving root's one update, and both
    /// motions of a step carry the root's wait.
    @Test("the root's phase reaches its steps")
    func phaseReachesTheSteps() throws {
        let layer = try source("ShellRootLayer.swift")
        #expect(
            layer.contains(
                ".environment(\\.rootDropping,arriving&&arrival==.drops)"
                    + ".environment(\\.rootWait,root.wait)"
            )
        )
        #expect(layer.contains("{$0.rootFade(arriving&&arrival==.fades)}"))
        // A step needs a container between it and the transition.
        #expect(
            layer.contains(
                "VStack(spacing:0){self}"
                    + ".transition(ShellRootTransition(root:root))"
            )
        )
        #expect(layer.occurrences(of: ".allowsHitTesting(!gone)") == 2)
        #expect(layer.occurrences(of: ".accessibilityHidden(gone)") == 2)
        // A bare `.offset` jumps inside a scoped animation.
        #expect(layer.contains("{$0.rootLift(gone).rootFade(gone)}"))
        // The lift travels only as an animatable distance.
        let motion = try source("ShellMotion.swift")
        #expect(motion.contains("structRootLift:ViewModifier,Animatable{"))
        #expect(motion.contains("varanimatableData:CGFloat{get{y}set{y="))
        // Each fade is one picture, not one per layer.
        #expect(motion.contains("compositingGroup().opacity(hidden?0:1)"))
        // A leaving root goes as one block, so its steps stay down.
        #expect(layer.contains("letarriving=phase==.willAppear"))
        #expect(layer.occurrences(of: "letgone=phase==.didDisappear") == 2)
        let column = try source("SettingsPageColumn.swift")
        // The items themselves, not one stack around them.
        #expect(
            column.contains(
                "_VariadicView.Tree(ArrivalColumnRoot(spacing:spacing))"
                    + "{content}"
            )
        )
        #expect(
            column.contains(
                "VStack(alignment:.leading,spacing:spacing)"
                    + "{ForEach(Array(children.enumerated())"
            )
        )
        #expect(
            column.contains(
                "letdelay=wait+ShellMotion.stepDelay(index)"
            )
        )
        // Each scope with its own curve.
        #expect(
            column.contains(
                "ShellMotion.drop.delay(delay)){$0.rootLift(dropping)}"
            )
        )
        #expect(
            column.contains(
                "ShellMotion.fade.delay(delay)){$0.rootFade(dropping)}"
            )
        )
        #expect(column.contains("child.arrivalStep(index)"))
    }

    /// The model says a fresh open is still; the block, the sidebar
    /// and the save pill each obey it.
    @Test("a still arrival moves nothing")
    func stillMovesNothing() throws {
        let layer = try source("ShellRootLayer.swift")
        #expect(layer.contains("guardarrival!=.stillelse{returnnil}"))
        #expect(layer.contains("arrival==.still?nil:animation"))
        #expect(
            try source("SettingsView+Chrome.swift").contains(
                "guardmodel.rootArrival!=.stillelse{returnnil}"
            )
        )
    }
}
