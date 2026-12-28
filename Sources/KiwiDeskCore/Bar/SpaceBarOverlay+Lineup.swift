import AppKit

/// The lineup cell and its rule (#4230): fixed at the run's outer
/// end, in the section's root, so the Spaces scroll beside it.
extension SpaceBarOverlay {
    /// The room the cell takes from the axis, split by the end it
    /// stands on; the run keeps what is between.
    struct LineupRoom: Equatable {
        let lead: CGFloat
        let trail: CGFloat
        var total: CGFloat { lead + trail }

        init(_ lineup: SpaceBarLineup?, depth: CGFloat, gap: CGFloat) {
            let extent = SpaceBarLineup.extent(
                lineup,
                depth: depth,
                gap: gap
            )
            let atEnd = lineup?.atEnd ?? false
            lead = atEnd ? 0 : extent
            trail = atEnd ? extent : 0
        }
    }

    /// Draws the cell beside a run drawn over `run`, along the axis
    /// in the root's coordinates; hides it where there is none.
    func placeLineup(
        _ lineup: SpaceBarLineup?,
        beside run: ClosedRange<CGFloat>,
        depth: CGFloat,
        horizontal: Bool,
        style: SpaceBarLook,
        glides: Bool
    ) {
        guard let lineup else {
            lineupView.isHidden = true
            lineupView.setHovered(false)
            lineupDivider.isHidden = true
            updateLineupGlass(nil, depth: depth, style: style, animated: false)
            return
        }
        let gap = style.itemGap
        let length = SpaceBarLineup.cellLength(depth: depth)
        let rule =
            lineup.atEnd
            ? run.upperBound + gap
            : run.lowerBound - gap - BarDivider.sectionThickness
        let start =
            lineup.atEnd
            ? rule + BarDivider.sectionThickness + gap
            : rule - gap - length
        let cell =
            horizontal
            ? CGRect(x: start, y: 0, width: length, height: depth)
            : CGRect(x: 0, y: start, width: depth, height: length)
        let joins = lineupView.isHidden
        lineupView.isHidden = false
        lineupDivider.isHidden = false
        lineupDivider.layer?.backgroundColor =
            BarDivider.color(textColor: style.itemColor).cgColor
        let ruleFrame = BarDivider.frame(
            at: rule,
            depth: depth,
            horizontal: horizontal,
            thickness: BarDivider.sectionThickness,
            lengthShare: BarDivider.sectionLengthShare
        )
        BarMotion.runLayout {
            moveFrame(lineupView, cell, glides && !joins)
            updateLineupGlass(
                cell,
                depth: depth,
                style: style,
                animated: glides && !joins
            )
            moveFrame(lineupDivider, ruleFrame, glides && !joins)
        }
        lineupView.glyphActions = glyphActions
        lineupView.configure(lineup, horizontal: horizontal, style: style)
    }
}
