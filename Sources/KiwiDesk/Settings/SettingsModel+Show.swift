import Foundation

extension SettingsModel {
    /// What opening Settings does to the model before the window
    /// comes forward (#1970): a fresh open reloads and returns to
    /// the page last shown this app session, else the first row it
    /// can draw — the backstop to `windowWillClose`, which owns "no
    /// draft outlives the window" (#2049, amending #455) — while a
    /// window already shown keeps its draft and the page the user
    /// is on. A navigating open sets its reveal first,
    /// which still lands either way.
    func prepareToShow(windowShown: Bool) {
        if !windowShown || !isDirty {
            reload()
        }
        guard !windowShown else { return }
        show(
            SettingsRootPreference.read(from: preferences),
            arrival: .still
        )
        // After the target settles, or Simple's live target finds
        // a page a stored one hid already moved.
        settleSimpleTarget()
        settleLanding()
        nav.resetSurfaces()
        settleReveal()
    }

    /// A fresh open that lands on a page opens on Advanced, so the
    /// landing plays no switch from a Simple nobody saw (#4152 ▸
    /// Ruling 7). A request the edit target hides changes no root.
    private func settleReveal() {
        guard
            nav.pendingReveal?.resolved(
                editingStoredProfile: editingStoredProfile
            ) != nil
        else { return }
        show(.advanced, arrival: .still)
    }

    /// Moves a page the sidebar no longer offers to the first row
    /// it does (#18, #4152). The write records the act that caused
    /// the repair, as any other does (#991).
    func settleLanding() {
        let landing = SettingsSidebarOrder.landing(
            destination,
            editingStoredProfile: editingStoredProfile
        )
        guard landing != destination else { return }
        destination = landing
    }
}
