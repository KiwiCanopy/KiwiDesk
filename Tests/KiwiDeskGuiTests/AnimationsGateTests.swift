import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The Animations card's gates (#3238, #4152 ▸ lane 4): one reason
/// at a time, the grey on the rows and never on the drawer.
@Suite("Animations gates (#4152)")
@MainActor
struct AnimationsGateTests {
    private static let events: [SettingKey] = [
        .colours(.animationsOnWindowResize),
        .colours(.animationsOnWindowSwap),
        .colours(.animationsOnRelayout),
        .colours(.animationsOnStateChange),
    ]

    private func gates(
        on: Int = 4,
        speedOff: Bool = false
    ) -> AnimationsGates {
        var settings = TilingSettings()
        for (index, path) in AnimationSettings.masterToggles.enumerated() {
            settings.animations[keyPath: path] = index < on
        }
        return AnimationsGates(settings: settings, animationsOff: speedOff)
    }

    @Test("every gated row of the card is accounted for")
    func everyGatedRowIsResolved() {
        let declared = Set(
            SettingKey.allCases.filter {
                $0.placement.container == .motion
                    && $0.placement.gate != nil
            }
        )
        #expect(
            declared
                == AnimationsGates.resolved.union(
                    AnimationsGates.resolvedElsewhere
                )
        )
        #expect(
            AnimationsGates.resolved
                .isDisjoint(with: AnimationsGates.resolvedElsewhere)
        )
    }

    @Test("Off greys the whole drawer and wins over the switch")
    func speedOffWins() {
        for on in [0, 2, 4] {
            let gates = gates(on: on, speedOff: true)
            for key in ColorsRowOrder.motionMore {
                #expect(gates.inertReason(for: key) == .speedOff)
            }
            #expect(MotionCard.summary(gates) == nil)
            #expect(MotionCard.needsMaster(gates) == nil)
        }
    }

    @Test("the switch off greys its four events and not itself")
    func masterOffGreysTheEvents() {
        LocalizationManager.shared.select("en")
        let off = gates(on: 0)
        #expect(off.inertReason(for: .colours(.animationsMaster)) == nil)
        for key in Self.events {
            #expect(off.inertReason(for: key) == .masterOff)
            #expect(gates(on: 1).inertReason(for: key) == nil)
        }
        #expect(MotionCard.needsMaster(off) == "Needs Animate windows")
        #expect(MotionCard.needsMaster(gates(on: 1)) == nil)
    }

    @Test("the shut drawer reads the events that play")
    func summaryReadsTheEvents() {
        LocalizationManager.shared.select("en")
        #expect(MotionCard.summary(gates(on: 0)) == "Off")
        #expect(MotionCard.summary(gates(on: 2)) == "On: 2 of 4")
        #expect(MotionCard.summary(gates(on: 4)) == "On")
    }

    /// One grey per row from one predicate; the drawer itself wears
    /// none, or its label could not be opened.
    @Test("the card greys rows through the resolver, never the drawer")
    func cardConsultsTheResolver() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/Looks/"
                        + "MotionCard.swift"
                )
        ).filter { !$0.isWhitespace }
        let grey = "row(for:key).modifier(GreyOut(active:greyed(key)))"
        #expect(source.components(separatedBy: grey).count == 3)
        #expect(source.components(separatedBy: "GreyOut(").count == 3)
        #expect(source.contains("returngates.inertReason(for:key)!=nil"))
        #expect(
            source.contains(
                "animationsOff:model.appWide.animationReduceMotion"
            )
        )
        #expect(source.contains("reduceMotion?nil:Self.summary(gates)"))
        #expect(source.contains("reduceMotion?nil:Self.needsMaster(gates)"))
    }
}
