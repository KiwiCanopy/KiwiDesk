import Foundation
import Testing

@testable import KiwiDeskCore

/// `StateCoordinator.orderSpaces` over mixed lists (#4530): the
/// promise every door that orders Spaces relies on.
@Suite("The Space order's merge (#4530)")
struct SpaceOrderMergeTests {
    private struct Case {
        var order: [SpaceID]
        var desired: [SpaceID]
        var held: Set<SpaceID>
    }

    /// Lists of up to nine Spaces, ids in `desired` repeated and
    /// unknown among them.
    private func cases() -> [Case] {
        var random = KeyReachModelTests.Generator(state: 4530)
        return (0..<2000).map { _ in
            let count = Int.random(in: 0...9, using: &random)
            let order = (1...9).shuffled(using: &random).prefix(count)
                .map { SpaceID($0) }
            let asked = Int.random(in: 0...9, using: &random)
            return Case(
                order: order,
                desired: (0..<asked).map { _ in
                    SpaceID(Int.random(in: 1...12, using: &random))
                },
                held: Set(
                    order.filter { _ in
                        Int.random(in: 0..<4, using: &random) == 0
                    }
                )
            )
        }
    }

    private func made(_ value: Case) -> StateCoordinator {
        var state = StateCoordinator()
        for space in state.workspaces.allSpaces {
            state.workspaces.removeSpace(space.id)
        }
        for id in value.order { state.workspaces.ensureSpace(id) }
        for id in value.held {
            state.heldSpaces[id] = HeldOrigin(
                name: id,
                screen: "A:1x1",
                icon: nil,
                arrangement: nil,
                temporary: nil
            )
        }
        return state
    }

    private func order(_ state: StateCoordinator) -> [SpaceID] {
        state.workspaces.allSpaces.map(\.id)
    }

    /// The Space ahead of `id` in `list`.
    private func before(_ id: SpaceID, in list: [SpaceID]) -> SpaceID? {
        list.firstIndex(of: id).flatMap { $0 == 0 ? nil : list[$0 - 1] }
    }

    @Test("Named ones as listed, the rest behind the same Space")
    func everyList() {
        var kept = 0
        for value in cases() {
            var state = made(value)
            state.orderSpaces(value.desired)
            let result = order(state)
            #expect(Set(result) == Set(value.order))
            #expect(result.count == value.order.count)

            var named: Set<SpaceID> = []
            let listed = value.desired.filter {
                value.order.contains($0) && named.insert($0).inserted
            }
            #expect(result.filter(named.contains) == listed)

            let last = value.held.subtracting(named)
            let tail = value.order.filter(last.contains)
            #expect(Array(result.suffix(tail.count)) == tail)

            let rest = value.order.filter { !last.contains($0) }
            for id in rest where !named.contains(id) {
                #expect(before(id, in: result) == before(id, in: rest))
                kept += 1
            }

            state.orderSpaces(value.desired)
            #expect(order(state) == result, "a second run moves one")
        }
        #expect(kept > 1000)
    }

    @Test("A Space is placed behind another, or first")
    func placed() {
        let spaces = (1...5).map { SpaceID($0) }
        var state = made(
            Case(order: spaces, desired: [], held: [SpaceID(5)])
        )
        state.placeSpace(SpaceID(4), after: SpaceID(1))
        #expect(order(state) == [1, 4, 2, 3, 5].map { SpaceID($0) })
        state.placeSpace(SpaceID(3), after: nil)
        #expect(order(state) == [3, 1, 4, 2, 5].map { SpaceID($0) })
    }
}
