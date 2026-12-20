import KiwiDeskCore

/// Localized screen count phrase, shared by the Profiles cards
/// — the Saved profiles subtitle, the Which-loads sentence and
/// the Desktops card's count groups (#1436).
@MainActor
func screensPhrase(_ count: Int) -> String {
    count == 1
        ? L("profiles.screens.one", "1 screen")
        : L("profiles.screens.many", "%1$d screens", count)
}

/// The screen counts a profile knows as one phrase (#3644 ▸
/// previews ruling 3): "2 screens", "1–2 screens", "1 or 3
/// screens"; a run of counts reads as a span.
@MainActor
func screensRangePhrase(_ counts: Set<Int>) -> String {
    let runs = ScreenCountRuns(counts).runs
    guard runs.count > 1 else {
        let run = runs[0]
        return run.count == 1
            ? screensPhrase(run.lowerBound)
            : L(
                "profiles.screens.range",
                "%1$d–%2$d screens",
                run.lowerBound,
                run.upperBound
            )
    }
    let (head, last) = screenRunPieces(runs)
    return L("profiles.screens.either", "%1$@ or %2$@ screens", head, last)
}

/// The counters' digits for the same counts: "2", "1–2", "1 or 3";
/// past two runs only the span, "2–7", the tooltip and VoiceOver
/// naming every count (#3769), so the column stays one width.
@MainActor
func screenCountDigits(_ counts: Set<Int>) -> String {
    let runs = ScreenCountRuns(counts).runs
    guard runs.count > 1 else { return screenRunText(runs[0]) }
    guard runs.count == 2 else {
        let span = runs[0].lowerBound...runs[runs.count - 1].upperBound
        return screenRunText(span)
    }
    let (head, last) = screenRunPieces(runs)
    return L("profiles.screens.either_bare", "%1$@ or %2$@", head, last)
}

/// Every run but the last joined as a list, and the last, for an
/// "or" frame: ("1, 3", "5").
@MainActor
private func screenRunPieces(
    _ runs: [ClosedRange<Int>]
) -> (head: String, last: String) {
    let pieces = runs.map(screenRunText)
    return (joinedCounts(pieces.dropLast()), pieces[pieces.count - 1])
}

/// Every count alone, ascending, as a plain list: "1, 2" (#4088).
@MainActor
func screenCountList(_ counts: Set<Int>) -> String {
    joinedCounts(counts.sorted().map(String.init))
}

@MainActor
private func joinedCounts(_ pieces: [String]) -> String {
    pieces.dropFirst().reduce(pieces.first ?? "") {
        L("profiles.screens.list_pair", "%1$@, %2$@", $0, $1)
    }
}

/// One run, bare: "3" or "1–2".
@MainActor
private func screenRunText(_ run: ClosedRange<Int>) -> String {
    run.count == 1
        ? String(run.lowerBound)
        : L(
            "profiles.screens.span",
            "%1$d–%2$d",
            run.lowerBound,
            run.upperBound
        )
}

/// Screen counts grouped into ascending runs of consecutive
/// counts, never empty: a profile knowing no screens reads as 0.
struct ScreenCountRuns: Equatable {
    let runs: [ClosedRange<Int>]

    init(_ counts: Set<Int>) {
        var runs: [ClosedRange<Int>] = []
        for count in counts.sorted() {
            if let last = runs.last, last.upperBound + 1 == count {
                runs[runs.count - 1] = last.lowerBound...count
            } else {
                runs.append(count...count)
            }
        }
        self.runs = runs.isEmpty ? [0...0] : runs
    }
}
