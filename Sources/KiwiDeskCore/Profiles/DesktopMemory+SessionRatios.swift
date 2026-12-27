import Foundation

extension DesktopMemory.ArrangementRatios {
    /// Every entry through `body`, an entry left empty dropped with
    /// the arrangement it empties (#2921).
    func mappingRatios(
        _ body: (HeldOrigin.Arrangement?, SpaceID, inout SessionRatios)
            -> Void
    ) -> Self {
        var kept: Self = [:]
        for (arrangement, sizes) in self {
            var out: DesktopMemory.SpaceRatios = [:]
            for (space, ratios) in sizes {
                var ratios = ratios
                body(arrangement, space, &ratios)
                if ratios != SessionRatios() { out[space] = ratios }
            }
            if !out.isEmpty { kept[arrangement] = out }
        }
        return kept
    }
}
