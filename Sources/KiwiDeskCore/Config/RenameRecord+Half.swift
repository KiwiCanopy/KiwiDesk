import Foundation

extension RenameRecord {
    /// One half's entries, and the names of what is on the page now, for
    /// a text set by hand.
    struct Half: Equatable, Sendable {
        var texts: [Place: Text] = [:]
        var spaces = RenameLog<SpaceID>()
        var lineups = RenameLog<String>()
        /// The files' name → the page's, for text from the files. Never
        /// pruned as the logs above are: a deleted item's old name may be
        /// another's here.
        var fileSpaces = RenameLog<SpaceID>()
        var fileLineups = RenameLog<String>()
        var touchedSpaces: Set<SpaceID> = []
        var touchedLineups: Set<String> = []

        var isEmpty: Bool { touchedSpaces.isEmpty && touchedLineups.isEmpty }

        var pageNames: PageRenames {
            PageRenames(spaces: fileSpaces.names, lineups: fileLineups.names)
        }

        var settled: Half {
            var half = Half()
            half.touchedSpaces = touchedSpaces
            half.touchedLineups = touchedLineups
            return half
        }

        func unrenamed(_ text: String, at place: Place) -> String {
            guard !isEmpty else { return text }
            if let known = texts[place], known.now == text { return known.was }
            return read(text, at: place)
        }

        /// `text` with the names the page's Spaces and lineups were
        /// opened with.
        private func read(_ text: String, at place: Place) -> String {
            switch place.family {
            case .appRule, .titledRule:
                return spaces.storedName(of: SpaceID(text))?.raw ?? text
            case .gesture, .shortcut:
                return PageRenames(
                    spaces: spaces.inverted.names,
                    lineups: lineups.inverted.names
                ).renamed(text)
            }
        }

        /// Every entry of `had` reads the same without the renames after
        /// one as ahead of it, one the rename left alone included: it may
        /// have had the new name already. `recording` are the entries to
        /// file whatever the rename made of them.
        mutating func log(
            _ had: [Place: String],
            to now: [Place: String],
            recording: Set<Place> = [],
            _ rename: (inout Half) -> Void
        ) {
            let had = had.map { place, text in
                (place, text, unrenamed(text, at: place))
            }
            rename(&self)
            for (place, text, was) in had {
                guard let now = now[place] else { continue }
                if now == text, !recording.contains(place),
                    read(now, at: place) == was
                {
                    if texts[place]?.now != now { texts[place] = nil }
                } else {
                    texts[place] = Text(was: was, now: now)
                }
            }
        }

        mutating func move(_ moved: (Place) -> Place) {
            let moves = texts.map { ($0.key, moved($0.key), $0.value) }
            for (old, new, _) in moves where old != new { texts[old] = nil }
            for (old, new, text) in moves where old != new {
                texts[new] = text
            }
        }
    }
}

extension RenameLog {
    /// The renames whose new name `held` still has.
    func keeping(_ held: Set<Name>) -> RenameLog {
        RenameLog(names.filter { held.contains($0.value) })
    }
}
