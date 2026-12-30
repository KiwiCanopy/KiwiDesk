import Foundation

/// A change from outside laid over a page with unsaved renames (#4477):
/// the files still have the old names, and a match by name fails.
extension RenameRecord {
    /// `layers`, a page's own, under the names the files have.
    public func inFileNames(_ layers: [KeyLayer]) -> [KeyLayer] {
        layers.map { $0.mappingRows(unrenamed) }
    }

    /// `layers`, once a change was laid over `inFileNames(page)`, under
    /// the page's names again: a row the change left alone has the text
    /// it had, and one it wrote goes by `names`, old name → new name.
    public func inPageNames(
        _ layers: [KeyLayer],
        of page: [KeyLayer],
        names: PageRenames
    ) -> [KeyLayer] {
        let had = Self.texts(page)
        return layers.map { layer in
            layer.mappingRows { row in
                row.mappingEndKeys { end in
                    let place = Place(end)
                    if let own = had[place],
                        unrenamed(own, at: place) == end.lua
                    {
                        return LineupLuaArg.running(own, end)
                    }
                    return LineupLuaArg.running(names.renamed(end.lua), end)
                } ?? row
            }
        }
    }
}

extension KeyLayer {
    fileprivate func mappingRows(
        _ change: (KeyBinding) -> KeyBinding
    ) -> KeyLayer {
        var layer = self
        layer.bindings = bindings.map(change)
        return layer
    }
}
