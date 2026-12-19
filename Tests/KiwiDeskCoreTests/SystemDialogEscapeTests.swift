import Testing

@testable import KiwiDeskCore

/// What the `AXSystemDialog` subrole decides at the ignore gate. An
/// accessory app's takes no #2072 escape with its buttons (#2239):
/// Spotlight draws its panel with them on macOS 27, so the subrole
/// is the launcher's evidence where a bundle id is not. A
/// buttonless one is a panel under either activation policy, since
/// an app that opens its Settings gains a Dock icon (#4082).
@Suite("System dialogs at the ignore gate (#2239, #4082)")
struct SystemDialogEscapeTests {
    /// The gate's verdict, read the way every reader reads it: the
    /// button asked only where `needsTitlebarButton` says it
    /// decides.
    private func ignores(
        _ bundleID: String = "com.example.bar",
        layer: Int = 26,
        subrole: String = "AXSystemDialog",
        accessory: Bool,
        button: Bool
    ) -> Bool {
        let dialog = FloatDetection.isRaisedSystemDialog(
            layer: layer,
            subrole: subrole
        )
        return FloatDetection.shouldIgnore(
            app: AppRef(bundleID: bundleID, name: ""),
            layer: layer,
            isAccessory: accessory,
            rules: IgnoreRules(),
            systemDialog: dialog,
            titlebarButton: FloatDetection.needsTitlebarButton(
                layer: layer,
                isAccessory: accessory,
                bundleID: bundleID,
                systemDialog: dialog
            ) && button
        )
    }

    /// Spotlight's panel (#2236) is named by no bundle entry; a
    /// layer-0 window of its app tiles.
    @Test("an accessory app's buttoned system dialog takes no escape")
    func systemDialogTakesNoEscape() {
        let spotlight = "com.apple.campo"
        #expect(ignores(spotlight, layer: 23, accessory: true, button: true))
        #expect(
            !ignores(
                spotlight,
                layer: 23,
                subrole: "AXStandardWindow",
                accessory: true,
                button: true
            )
        )
        #expect(!ignores(spotlight, layer: 0, accessory: true, button: true))
        #expect(!FloatDetection.ignoresRaisedWindows(bundleID: spotlight))
    }

    @Test(
        "a raised buttonless system dialog is ignored whatever the policy",
        arguments: [false, true]
    )
    func buttonlessDialogIsAPanel(accessory: Bool) {
        #expect(ignores(accessory: accessory, button: false))
        #expect(!ignores(layer: 0, accessory: accessory, button: false))
    }

    /// A wrong ignore has no per-window way back (#1810), so a
    /// regular app's window goes only on both pieces of evidence.
    @Test("a regular app's buttoned dialog and other panels are kept")
    func regularAppsKeepTheRest() {
        #expect(!ignores(accessory: false, button: true))
        for subrole in [
            "AXUnknown", "AXDialog", "AXFloatingWindow", "AXStandardWindow",
            "",
        ] {
            #expect(
                !ignores(subrole: subrole, accessory: false, button: false),
                "\(subrole)"
            )
        }
    }

    /// Ghostty's own entry decides its windows: the modal-panel
    /// level is its update alert, kept without a button (#2200).
    @Test("Ghostty's alert is kept on this subrole too")
    func ghosttyKeepsItsAlert() {
        let ghostty = "com.mitchellh.ghostty"
        let alert = FloatDetection.modalPanelLayer
        #expect(
            !ignores(ghostty, layer: alert, accessory: false, button: false)
        )
        #expect(ignores(ghostty, layer: 3, accessory: false, button: false))
    }

    /// A focus report for the panel arms the #244 distrust as a
    /// launcher's does, and a buttoned dialog, which the gate
    /// admits, arms none.
    @Test("a regular app's untracked dialog is an ignored panel")
    func untrackedDialogIsAPanel() {
        func panel(dialog: Bool, button: Bool) -> Bool {
            FloatDetection.isBuiltInIgnoredPanel(
                bundleID: "com.example.bar",
                layer: 26,
                isAccessory: false,
                systemDialog: dialog,
                titlebarButton: button
            )
        }
        #expect(panel(dialog: true, button: false))
        #expect(!panel(dialog: true, button: true))
        #expect(!panel(dialog: false, button: false))
    }

    @Test("a layer-0 window costs no subrole read")
    func subroleReadIsLazy() {
        var reads = 0
        func subrole() -> String {
            reads += 1
            return "AXSystemDialog"
        }
        // Into a let: `#expect` evaluates an autoclosure argument.
        let flat = FloatDetection.isRaisedSystemDialog(
            layer: 0,
            subrole: subrole()
        )
        #expect(!flat)
        #expect(reads == 0)
        let raised = FloatDetection.isRaisedSystemDialog(
            layer: 8,
            subrole: subrole()
        )
        #expect(raised)
        #expect(reads == 1)
    }

    /// The button is asked only where it decides.
    @Test("the button is asked of a regular app's dialog alone")
    func buttonIsAskedWhereItDecides() {
        func asks(
            _ bundleID: String? = nil,
            layer: Int = 8,
            accessory: Bool,
            dialog: Bool
        ) -> Bool {
            FloatDetection.needsTitlebarButton(
                layer: layer,
                isAccessory: accessory,
                bundleID: bundleID,
                systemDialog: dialog
            )
        }
        #expect(asks(accessory: false, dialog: true))
        #expect(!asks(accessory: false, dialog: false))
        #expect(asks(accessory: true, dialog: false))
        #expect(!asks(accessory: true, dialog: true))
        #expect(!asks(layer: 0, accessory: false, dialog: true))
        #expect(!asks("com.raycast.macos", accessory: false, dialog: true))
    }
}
