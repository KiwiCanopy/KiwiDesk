import ApplicationServices
import Foundation
import Testing

@testable import KiwiDeskCore

/// The loop's half of #3876: an untracked focus report whose
/// element is a sheet hangs from a tracked window names that
/// window, and nothing else does; nor does any report while no sheet
/// of its app is awaited. The AX read is a seam; the parent resolves
/// from the tracked map alone.
@Suite("Sheet focus signal (#3876)")
@MainActor
struct SheetFocusSignalTests {
    private let pid: pid_t = 900_382
    private let parent = WindowID(10)
    private let sheet = WindowID(77)

    /// Inert AX values, never messaged past the seam.
    private var parentElement: AXUIElement {
        AXUIElementCreateApplication(pid)
    }
    private var sheetElement: AXUIElement {
        AXUIElementCreateApplication(pid + 1)
    }

    private func makeLoop(
        tracked: Bool = true,
        isSheet: Bool = true,
        awaited: Bool = true
    ) -> (EventLoop, () -> [WindowID], () -> Int) {
        let loop = EventLoop()
        loop.onLog = { _ in }
        if tracked { loop.elements[pid] = [parent: parentElement] }
        let element = parentElement
        var reads = 0
        loop.sheetFocus.readParent = { _ in
            reads += 1
            return isSheet ? element : nil
        }
        let pid = self.pid
        loop.sheetFocus.awaits = { $0 == pid && awaited }
        var heard: [WindowID] = []
        loop.sheetFocus.onParent = { heard.append($0) }
        return (loop, { heard }, { reads })
    }

    private func report(_ loop: EventLoop) {
        loop.classifyUntrackedFocus(
            id: sheet,
            pid: pid,
            bundleID: "com.apple.TextEdit",
            isAccessory: false,
            element: sheetElement,
            channel: "focus"
        )
    }

    @Test("A sheet over a tracked window names the window")
    func namesTheParent() {
        let (loop, heard, _) = makeLoop()
        report(loop)
        #expect(heard() == [parent])
    }

    @Test("An element that is no sheet names nothing")
    func notASheet() {
        let (loop, heard, _) = makeLoop(isSheet: false)
        report(loop)
        #expect(heard().isEmpty)
    }

    @Test("A sheet over an untracked window names nothing")
    func untrackedParent() {
        let (loop, heard, _) = makeLoop(tracked: false)
        report(loop)
        #expect(heard().isEmpty)
    }

    /// The activation channel carries no element, so it never
    /// reads a sheet.
    @Test("A report with no element names nothing")
    func noElement() {
        let (loop, heard, _) = makeLoop()
        loop.classifyUntrackedFocus(
            id: sheet,
            pid: pid,
            bundleID: "com.apple.TextEdit",
            isAccessory: false,
            element: nil,
            channel: "activation"
        )
        #expect(heard().isEmpty)
    }

    /// Nothing awaited: no AX read at all, so an app's own sheet,
    /// or any panel focus, costs nothing.
    @Test("A sheet nobody awaits is not read")
    func notAwaited() {
        let (loop, heard, reads) = makeLoop(awaited: false)
        report(loop)
        #expect(heard().isEmpty)
        #expect(reads() == 0)
    }
}
