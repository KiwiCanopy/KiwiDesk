import Testing

@testable import KiwiDeskCore

/// A symbol lookup costs AppKit 20 to 50 µs, and every bar pass asks
/// it for each configured icon, so one name is looked up once.
@Suite("Symbol verdicts are kept")
@MainActor
struct SymbolVerdictsTests {
    @Test("A name is read once, either answer", arguments: [true, false])
    func readsOnce(answer: Bool) {
        var verdicts = SymbolVerdicts()
        var reads = 0
        for _ in 0..<3 {
            let verdict = verdicts.verdict(of: "book") {
                reads += 1
                return answer
            }
            #expect(verdict == answer)
        }
        #expect(reads == 1)
    }

    @Test("The store never passes its limit")
    func staysBounded() {
        var verdicts = SymbolVerdicts()
        for index in 0...SymbolVerdicts.limit {
            _ = verdicts.verdict(of: "\(index)") { true }
            #expect(verdicts.known.count <= SymbolVerdicts.limit)
        }
        #expect(verdicts.verdict(of: "0") { true })
    }

    @Test("The classifier answers through the store")
    func classifierKeepsItsAnswer() {
        KiwiCore.symbolVerdicts = SymbolVerdicts()
        #expect(KiwiCore.iconIsSymbol("book"))
        #expect(!KiwiCore.iconIsSymbol("⭐"))
        #expect(KiwiCore.symbolVerdicts.known == ["book": true, "⭐": false])
    }
}
