import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// A control in a dependent well stays on the shared label column
/// (#4152 ▸ Ruling 11): the well narrows the column by exactly its
/// own leading padding, and a well inside a well (or inside a
/// disclosure's content) draws no second padding. Measured from the
/// laid-out rows, never from the constants.
///
/// Main-actor spend: one hosted stack of three rows in an offscreen
/// window, with run-loop spins until every control has reported.
@Suite("Dependent well keeps the axis (#4152)", .serialized)
@MainActor
struct DependentWellAxisTests {
    /// Where each test control drew, in the host's coordinates.
    private final class Probe {
        var x: [String: CGFloat] = [:]
        var label: [String: CGFloat] = [:]
    }

    /// The one hang guard: a spin exits the moment its state holds,
    /// so only a genuine hang reaches it (tests.md ▸ Async tests).
    private static let hangGuard: TimeInterval = 30

    private func spin(until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(Self.hangGuard)
        while !done(), Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }

    private func row(_ id: String, _ probe: Probe) -> some View {
        SettingsRowShape {
            Text(verbatim: id)
                .onGeometryChange(for: CGFloat.self) {
                    $0.frame(in: .named("host")).minX
                } action: {
                    probe.label[id] = $0
                }
        } control: {
            Color.clear
                .frame(width: 40, height: 12)
                .onGeometryChange(for: CGFloat.self) {
                    $0.frame(in: .named("host")).minX
                } action: {
                    probe.x[id] = $0
                }
        }
    }

    private func measure(_ view: some View, _ probe: Probe) {
        let rooted =
            view
            .frame(width: 640, alignment: .topLeading)
            .coordinateSpace(name: "host")
            .environment(\.settingsWidth, .wide)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        defer { window.orderOut(nil) }
        let host = NSHostingView(rootView: rooted)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        spin { probe.x.count == 3 && probe.label.count == 3 }
    }

    @Test("a control in a well starts where one outside does")
    func wellKeepsTheAxis() throws {
        let probe = Probe()
        measure(
            VStack(alignment: .leading) {
                row("flat", probe)
                DependentWell(greyed: false) {
                    row("well", probe)
                    DependentWell(greyed: false) {
                        row("nested", probe)
                    }
                }
            },
            probe
        )
        let flat = try #require(probe.x["flat"])
        let well = try #require(probe.x["well"])
        let nested = try #require(probe.x["nested"])
        // Not vacuous: the column put the control past the label.
        #expect(flat >= SettingsMetrics.labelColumn)
        #expect(abs(well - flat) < 0.5, "well \(well) vs \(flat)")
        #expect(abs(nested - flat) < 0.5, "nested \(nested) vs \(flat)")
        // The control alone cannot tell a nested well that pads and
        // narrows again from one that does neither; the label can.
        let flatLabel = try #require(probe.label["flat"])
        let wellLabel = try #require(probe.label["well"])
        let nestedLabel = try #require(probe.label["nested"])
        let inset = SettingsMetrics.dependentWellInset
        #expect(abs(wellLabel - flatLabel - inset) < 0.5)
        #expect(abs(nestedLabel - wellLabel) < 0.5, "nested pads again")
    }

    @Test("a well narrows the column by its padding")
    func innerColumn() {
        #expect(
            DependentWell<EmptyView>.innerColumn(210)
                == 210 - SettingsMetrics.dependentWellInset
        )
    }
}
