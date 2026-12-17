import AppKit
import Testing

@testable import KiwiDesk

/// One press turns one page of the tour, wherever the next page's
/// button takes the last one's place (#3959, #3963).
@Suite("A press that goes on (#3959, #3963)")
@MainActor
struct ContinuedPressTests {
    private func click(
        _ type: NSEvent.EventType,
        count: Int,
        at time: TimeInterval = 0
    ) throws -> NSEvent {
        try #require(
            NSEvent.mouseEvent(
                with: type,
                location: .zero,
                modifierFlags: [],
                timestamp: time,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: count,
                pressure: 1
            )
        )
    }

    private func returnKey(
        _ type: NSEvent.EventType = .keyDown,
        repeated: Bool
    ) throws -> NSEvent {
        try #require(
            NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                characters: "\r",
                charactersIgnoringModifiers: "\r",
                isARepeat: repeated,
                keyCode: 36
            )
        )
    }

    @Test("a double-click's second click and a held key go on")
    func goesOn() throws {
        #expect(try click(.leftMouseUp, count: 2).continuesPress)
        #expect(try click(.leftMouseDown, count: 2).continuesPress)
        #expect(try click(.leftMouseUp, count: 3).continuesPress)
        #expect(try returnKey(repeated: true).continuesPress)
    }

    @Test("a press of its own does not")
    func ownPress() throws {
        #expect(try !click(.leftMouseUp, count: 1).continuesPress)
        #expect(try !returnKey(repeated: false).continuesPress)
        #expect(try !returnKey(.keyUp, repeated: false).continuesPress)
        // An event with neither count nor repeat must not raise.
        let other = try #require(
            NSEvent.otherEvent(
                with: .applicationDefined,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 0,
                data1: 0,
                data2: 0
            )
        )
        #expect(!other.continuesPress)
    }

    /// An accessibility press after a double-click reads the old
    /// click again and must get through.
    @Test("each event is refused once")
    func refusedOnce() throws {
        var press = ContinuedPress()
        let second = try click(.leftMouseUp, count: 2, at: 1)
        let third = try click(.leftMouseUp, count: 3, at: 2)
        let next = try click(.leftMouseUp, count: 1, at: 3)
        let answers = [second, second, third, next, nil].map {
            press.refuses($0)
        }
        #expect(answers == [true, false, true, false, false])
    }

    /// The walk a user takes: a click on each page, its second click
    /// landing on the next page's button.
    @Test("a double-click on Continue turns one page")
    func oneClickOnePage() throws {
        let model = OnboardingModel()
        model.beginPresentation(at: .spaces)
        model.goOn(on: try click(.leftMouseUp, count: 1, at: 1)) {
            model.advance()
        }
        model.goOn(on: try click(.leftMouseUp, count: 2, at: 2)) {
            model.advance()
        }
        #expect(model.step == .looks)
        // An accessibility press reads that click again.
        model.goOn(on: try click(.leftMouseUp, count: 2, at: 2)) {
            model.advance()
        }
        #expect(model.step == .bars)
        model.goOn(on: try returnKey(repeated: true)) { model.advance() }
        #expect(model.step == .bars)
        model.goOn(on: nil) { model.advance() }
        #expect(model.step == .keys)
    }

    /// The button asks the press of its own event, and no page draws
    /// a Continue, or takes Return, beside it.
    @Test("every page leads on through the one button")
    func oneButton() throws {
        let folder = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Onboarding")
        let files = try FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil
        )
        let home = "OnboardingContinueButton.swift"
        var mounts: [String] = []
        for file in files where file.pathExtension == "swift" {
            let name = file.lastPathComponent
            let source = try SourceScan.strippedSource(at: file)
                .filter { !$0.isWhitespace }
            let count = { (needle: String) in
                source.components(separatedBy: needle).count - 1
            }
            #expect(
                count("\"onboarding.continue\"") == (name == home ? 1 : 0),
                "\(name)"
            )
            // Open System Settings and Start Tiling stay put on the
            // grant page, so each is a press of its own.
            let returns = [home: 1, "OnboardingView+Grant.swift": 2]
            #expect(
                count(".keyboardShortcut(.defaultAction)")
                    == returns[name, default: 0],
                "\(name)"
            )
            if name == home {
                #expect(
                    count("model.goOn(on:NSApp.currentEvent,action)") == 1
                )
            } else if count("OnboardingContinueButton(") > 0 {
                mounts.append(name)
            }
        }
        #expect(
            mounts.sorted() == [
                "OnboardingBarsStep.swift", "OnboardingLooksStep.swift",
                "OnboardingSwitcherStep.swift",
                "OnboardingView+Closing.swift",
                "OnboardingView+Gestures.swift",
                "OnboardingView+Grant.swift", "OnboardingView+Keys.swift",
                "OnboardingView+Spaces.swift",
            ]
        )
    }
}
