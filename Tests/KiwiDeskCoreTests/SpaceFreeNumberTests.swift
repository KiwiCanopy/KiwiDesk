import Testing

@testable import KiwiDeskCore

/// One "next Space number" rule (#1531): the smallest positive
/// number no Space is called, so a minted Space is always a digit.
@Suite("Smallest free Space number")
struct SpaceFreeNumberTests {
    @Test("a gap is filled before the end is extended")
    func fillsTheGap() {
        #expect(
            SpaceID.smallestFreeNumber(among: [1, 3, 4]) == SpaceID(2)
        )
        #expect(
            SpaceID.smallestFreeNumber(among: [1, 2, 3]) == SpaceID(4)
        )
        #expect(SpaceID.smallestFreeNumber(among: []) == SpaceID(1))
    }

    @Test("named Spaces take no number")
    func namesAreIgnored() {
        let ids: [SpaceID] = ["Work", "3a", 1]
        #expect(SpaceID.smallestFreeNumber(among: ids) == SpaceID(2))
    }

    @Test("Only T and a plain number is in the T series")
    func temporarySeries() {
        let read = [
            "T1", "T12", "T0", "T01", "T", "t1", "T1x", "T-1", "T+1", "1",
        ]
        .map { SpaceID($0).temporarySeriesNumber }
        #expect(read == [1, 12, nil, nil, nil, nil, nil, nil, nil, nil])
        let ids = ["T1", "3", "T3", "T02"].map { SpaceID($0) }
        #expect(
            SpaceID.smallestFreeTemporary(among: ids) == SpaceID("T2")
        )
    }

    @Test("Names sort with T10 behind T2")
    func sorted() {
        let sorted = ["T1x", "mail", "T10", "2", "S", "T2", "10", "T"]
        #expect(
            SpaceID.numericLexicalSorted(sorted.map { SpaceID($0) })
                .map(\.raw)
                == ["2", "10", "S", "T", "T2", "T10", "T1x", "mail"]
        )
    }
}
