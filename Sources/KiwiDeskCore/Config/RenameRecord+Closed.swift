import Foundation

/// Spaces closed outside a page with unsaved renames (#4486): the files
/// name them, and the page may call another Space so by now.
extension RenameRecord {
    /// Takes every shortcut and gesture that names one of `spaces` in the
    /// files off `page`, and the rows a rename hid of theirs.
    public mutating func removeRuns(
        naming spaces: Set<SpaceID>,
        from page: inout GuiConfig
    ) {
        drop(naming: spaces)
        let kept = inFileNames(page.layers).removingRows(naming: spaces)
        let layers = inPageNames(kept.layers, of: page.layers)
        page.layers = freeing(layers, from: page)
        // The resolved maps lie over the seeds alone, so a dropped run
        // reads as Core's files resolve it (#3870).
        let had = Self.texts(page.gesture)
        page.gesture = inFileNames(page.gesture)
            .removingRuns(naming: spaces, over: page.shortcutBase)
            .mappingTexts { place, text in had[place] ?? text }
        // A gesture's place is its key, which the next one bound there
        // takes over.
        let left = Self.texts(page.gesture)
        for place in had.keys where left[place] == nil {
            ruleHalf.texts[place] = nil
        }
    }

    /// `gestures`, a page's own, under the names the files have.
    func inFileNames(_ gestures: LayerGestures) -> LayerGestures {
        gestures.mappingTexts { place, text in unrenamed(text, at: place) }
    }
}

extension LayerGestures {
    /// These gestures with each command's text changed by its place.
    fileprivate func mappingTexts(
        _ change: (RenameRecord.Place, String) -> String
    ) -> LayerGestures {
        mapLayers { layer, map in
            var map = map
            for (key, entry) in map.entries {
                guard case .bound(let action) = entry else { continue }
                let spelling = LayerGestureKey(layer, key).spelling
                map[key] = .bound(
                    action.mappingArms { arm, lua in
                        change(.init(.gesture, spelling, arm: arm), lua)
                    }
                )
            }
            return map
        }
    }
}
