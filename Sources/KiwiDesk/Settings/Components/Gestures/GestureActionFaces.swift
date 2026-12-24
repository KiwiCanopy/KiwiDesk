import KiwiDeskCore
import SwiftUI

/// What a gesture row, its axes and its directions show for the
/// action they run: the rows draw these and the card measures them,
/// so a face cannot be drawn unmeasured.
@MainActor
struct GestureActionFaces {
    let key: GestureKey
    let action: GestureAction?
    let catalog: SequenceActionCatalog

    /// The row's: a command reads the catalogue; a family, a split,
    /// a grab or nothing yet reads its own words.
    func row(_ id: UUID) -> SequencePickFace {
        if case .run(let run) = action {
            return SequencePickFace(
                id: id,
                kind: run.kind,
                lua: run.lua,
                desc: run.meta.desc
            )
        }
        return words(rowTitle, id)
    }

    /// The row's action in words, for its recorder's name.
    var rowTitle: String {
        switch action {
        case nil: GestureListWords.chooseAction
        case .family(let family): GestureListWords.family(family)
        case .split(let split): GestureListWords.face(split, on: key.input)
        case .grab(let grab): GestureListWords.grab(grab)
        case .run(let run):
            AppleShortcutAction.name(from: run.lua)
                ?? catalog.command(running: run.lua)?.resolvedLabel
                ?? GestureListWords.value(action, on: key.input)
        }
    }

    /// An axis's: its family, or "Per direction".
    func axis(_ axis: GestureAxis, _ id: UUID) -> SequencePickFace {
        words(
            GestureListEdits.family(of: action, on: axis)
                .map(GestureListWords.family)
                ?? GestureListWords.perDirection(key.input),
            id
        )
    }

    /// A direction's step; a family's reads its catalogue name, else
    /// the arm's own words.
    func direction(
        _ direction: GestureDirection,
        _ id: UUID
    ) -> SequencePickFace {
        let arms = GestureListEdits.arms(of: action, on: key.input)
        guard let arm = arms?[direction] else {
            return words(GestureListWords.chooseAction, id)
        }
        var title: String?
        if let family = family(toward: direction),
            catalog.command(running: arm.lua) == nil
        {
            title = GestureListWords.arm(family, toward: direction)
        }
        return SequencePickFace(
            id: id,
            kind: arm.kind,
            lua: arm.lua,
            desc: arm.meta.desc,
            title: title
        )
    }

    /// The family a direction steps by: the row's, or its axis's on
    /// a swipe (#1873).
    private func family(
        toward direction: GestureDirection
    ) -> GestureFamily? {
        if case .family(let family) = action { return family }
        return GestureAxis(of: direction).flatMap {
            GestureListEdits.family(of: action, on: $0)
        }
    }

    private func words(_ title: String, _ id: UUID) -> SequencePickFace {
        SequencePickFace(id: id, kind: .navigation, lua: "", title: title)
    }

    /// Every face the row can show as it stands, open or shut.
    var all: [SequencePickFace] {
        let id = UUID()
        var faces = [row(id)]
        if GestureListEdits.splitsByAxis(key.input) {
            faces += GestureAxis.allCases.map { axis($0, id) }
        }
        return faces + key.input.directions.map { direction($0, id) }
    }

    /// Every word the row's lead can hold, open or shut.
    static func names(_ input: GestureInput) -> [String] {
        let axes =
            GestureListEdits.splitsByAxis(input)
            ? GestureAxis.allCases.map { GestureListWords.axis($0) } : []
        return [GestureListWords.short(input)] + axes
            + input.directions.map { GestureListWords.direction($0) }
    }
}
