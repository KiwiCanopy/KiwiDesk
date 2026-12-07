import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// What a display's readout says (#678 Phase 3, turn 13b).
///
/// Written after guard-prover found the sentence had NO
/// behavioural test at all: its zero arm could be made
/// unreachable and the follows-main term could be dropped from
/// `held(on:isMain:)` with the whole 2819-test suite green — and
/// that term is itself the fix for a defect this turn shipped and
/// caught in review ("0 Spaces here" on every card of a desk
/// where every space follows main). A source scan held the keys;
/// nothing held the arithmetic that chooses between them.
///
/// `@MainActor` because `ScreenReadout` is: `L()` routes through
/// the main-actor locale catalog.
@MainActor
@Suite("Monitor readout sentence")
struct ScreenReadoutTests {
    /// Every assertion below compares `L()` output to English,
    /// so each test pins the shared manager as its FIRST line —
    /// "System default" resolves the HOST's language, and on a
    /// German machine every sentence here came back from
    /// `de.json` (caught 2026-08-09; `ShortcutsSelfRowTests` is
    /// the standing idiom). Inside the body, not `init`:
    /// suites interleave on the main actor at the init→body
    /// hop, and `LocalizationManagerTests`' own select() calls
    /// landed in that window — a synchronous body has no
    /// suspension point for them to land in.
    private func pinEnglish() {
        LocalizationManager.shared.select("en")
    }

    private func display(
        _ id: UInt32,
        _ name: String = "Desk"
    ) -> Display {
        Display(
            id: DisplayID(id),
            name: name,
            frame: CGRect(x: 0, y: 0, width: 2560, height: 1440)
        )
    }

    /// A display holding nothing says so, rather than reaching the
    /// plural arm and reading "0 Spaces here".
    @Test("zero takes its own sentence")
    func zeroHasItsOwnPhrase() {
        pinEnglish()
        let empty = ScreenReadout.sentence(held: 0, showing: nil)
        #expect(empty == "No Spaces here")
        #expect(!empty.contains("0"))
    }

    /// …and keeps it even when a space is up on that screen: our
    /// own accounting says the display holds nothing, so a
    /// sentence claiming both would contradict itself.
    @Test("zero keeps its sentence when something is showing")
    func zeroIgnoresShowing() {
        pinEnglish()
        let sentence = ScreenReadout.sentence(
            held: 0,
            showing: SpaceID("code")
        )
        #expect(sentence == "No Spaces here")
    }

    /// One and many are separate PHRASES, not a number glued to an
    /// English plural — the reason the count never appears as
    /// "%1$d Space(s)".
    @Test("one and many are different sentences")
    func countPhrasesDiffer() {
        pinEnglish()
        let one = ScreenReadout.sentence(held: 1, showing: nil)
        let many = ScreenReadout.sentence(held: 4, showing: nil)
        #expect(one == "1 Space here")
        #expect(many == "4 Spaces here")
        #expect(one != many)
    }

    /// The showing clause NAMES the space rather than dropping the
    /// id in bare: ids are commonly numeric, and "3 Spaces here ·
    /// 2 is showing" is two numerals with no noun on either.
    @Test("the showing clause names its Space")
    func showingNamesTheSpace() {
        pinEnglish()
        let sentence = ScreenReadout.sentence(
            held: 3,
            showing: SpaceID("code")
        )
        #expect(sentence.contains("3 Spaces here"))
        #expect(sentence.contains("Space code is showing"))
        // One sentence, not a phrase composed into a frame: the
        // count arm and the showing arm are one key each.
        #expect(
            sentence == "3 Spaces here · Space code is showing"
        )
    }

    @Test("one-with-showing has its own sentence too")
    func singularWithShowing() {
        pinEnglish()
        #expect(
            ScreenReadout.sentence(
                held: 1,
                showing: SpaceID("web")
            ) == "1 Space here · Space web is showing"
        )
    }

    // MARK: - What the count is counted from

    /// The main display HOLDS the spaces that follow main — they
    /// are on that screen right now, which is what the readout
    /// claims to answer.
    ///
    /// This is the term guard-prover could delete with the whole
    /// suite green, and deleting it returns the exact defect this
    /// turn fixed: a desk where every space follows main reads
    /// "No Spaces here" on the display they are all sitting on.
    @Test("the main display counts the strip's Spaces")
    func mainCountsTheStrip() {
        pinEnglish()
        let desk = display(1)
        let other = display(2, "Other")
        let rows = ScreensFamilyRows(
            spaces: [
                SpaceID("code"), SpaceID("web"), SpaceID("chat"),
            ],
            resolutions: [
                SpaceID("chat"): .pinned(desk.fingerprint),
                SpaceID("code"): .main,
                SpaceID("web"): .main,
            ],
            pins: [SpaceID("chat"): desk.fingerprint],
            displays: [desk, other]
        )
        // One carded chip, two in the strip.
        #expect(rows.chips(on: desk.fingerprint).count == 1)
        #expect(rows.followingMain.count == 2)
        #expect(rows.held(on: desk.fingerprint, isMain: true) == 3)
        // A display that is NOT main holds only its own.
        #expect(rows.held(on: desk.fingerprint, isMain: false) == 1)
    }

    /// The everything-follows-main desk on one screen, end to end:
    /// with no strip its card draws the unpinned chips, or it renders
    /// "No Spaces here" while three spaces sit on that screen.
    @Test("a follows-main desk does not read as empty")
    func followsMainDeskIsNotEmpty() {
        pinEnglish()
        let desk = display(1)
        let spaces = [
            SpaceID("code"), SpaceID("web"), SpaceID("chat"),
        ]
        let rows = ScreensFamilyRows(
            spaces: spaces,
            resolutions: Dictionary(
                uniqueKeysWithValues: spaces.map { ($0, .main) }
            ),
            pins: [:],
            displays: [desk]
        )
        let sentence = ScreenReadout.sentence(
            held: rows.held(on: desk.fingerprint, isMain: true),
            showing: SpaceID("code")
        )
        #expect(sentence.hasPrefix("3 Spaces here"))
        #expect(!sentence.contains("No Spaces here"))
    }
}
