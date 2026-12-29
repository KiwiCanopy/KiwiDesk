import Foundation
import KiwiDeskCore

/// The Settings lens page's draft over the STORED lenses (#2103
/// rulings 29, 38, 39, 40): the whole list as the page holds it,
/// each lens with the name it is stored under, the stored lenses
/// it deleted and the profiles each one is picked to reach. Seeded
/// from `KiwiCore.kiwiVisionStoredLenses`, never the live list, so
/// a session `define_lens` or `delete_lens` never reaches a Save.
struct LensEdits: Equatable {
    var lenses: [DraftLens]
    /// Stored names the draft deleted.
    var deleted: [String] = []
    /// The saved profiles each lens reaches, keyed by its page
    /// name; a lens it does not name keeps its stored reach.
    var reach: [String: Set<String>] = [:]

    /// The stored lenses the draft was seeded from.
    let seed: [VisionLens]

    /// The draft that changes nothing.
    init(stored: [VisionLens]) {
        seed = stored
        lenses = stored.map { DraftLens(lens: $0, stored: $0.name) }
    }

    /// The page's lenses, in order.
    var current: [VisionLens] { lenses.map(\.lens) }

    /// Every rename, stored name → page name; a respelling counts.
    var renames: [String: String] {
        var map: [String: String] = [:]
        for draft in lenses {
            if let stored = draft.stored, stored != draft.lens.name {
                map[stored] = draft.lens.name
            }
        }
        return map
    }

    /// Whether a Save of this draft writes nothing.
    func isInert(over stored: [VisionLens]) -> Bool {
        current == stored && deleted.isEmpty && reach.isEmpty
    }

    /// This draft over the lenses `stored` since it was seeded
    /// (#4461): a lens it left alone, a new one and a deleted one are
    /// as stored, and an edited one keeps the fields the store did
    /// not change. A name the store took goes to the stored lens.
    func rebased(onto stored: [VisionLens]) -> LensEdits {
        var next = LensEdits(stored: stored)
        next.deleted = deleted.filter { gone in
            stored.contains { AppWideSettings.sameLens($0.name, gone) }
        }
        next.lenses.removeAll { draft in
            next.deleted.contains {
                AppWideSettings.sameLens($0, draft.lens.name)
            }
        }
        for at in next.lenses.indices {
            let kept = next.lenses[at].lens
            guard
                let mine = lenses.first(where: {
                    $0.stored.map {
                        AppWideSettings.sameLens($0, kept.name)
                    } ?? false
                }),
                let old = seed.first(where: { $0.name == mine.stored })
            else { continue }
            var lens = mine.lens.taking(kept, over: old)
            let taken = stored.contains {
                $0.name != kept.name
                    && AppWideSettings.sameLens($0.name, lens.name)
            }
            if taken { lens.name = kept.name }
            next.lenses[at].lens = lens
        }
        let names = next.lenses.map(\.lens.name)
        next.lenses += lenses.filter { draft in
            draft.stored == nil
                && !names.contains {
                    AppWideSettings.sameLens($0, draft.lens.name)
                }
        }
        let pages = Set(next.current.map(\.name))
        next.reach = reach.filter { pages.contains($0.key) }
        return next
    }

    /// `list` with the draft's CHANGES laid over it: a deleted lens
    /// goes, an edited or renamed one replaces its stored name's
    /// entry in place, a new one is appended, and a lens the draft
    /// left as stored keeps whatever `list` holds for it — so on the
    /// live list a session `define_lens` or `delete_lens` survives a
    /// Save, and on the settled list the result is the page's. Every
    /// target is found before any write, so a swap merges nothing. One
    /// name comparison throughout (`sameLens`).
    func applied(to list: [VisionLens]) -> [VisionLens] {
        var result = list.filter { lens in
            !deleted.contains { AppWideSettings.sameLens($0, lens.name) }
        }
        // Every target found in the list as it was, so a swap's
        // second rename cannot land on the first one's write.
        let changed = lenses.filter { draft in
            draft.lens
                != draft.stored.flatMap { name in
                    seed.first { $0.name == name }
                }
        }
        let targets = changed.map { draft in
            let key = draft.stored ?? draft.lens.name
            return result.firstIndex {
                AppWideSettings.sameLens($0.name, key)
            }
        }
        for (draft, at) in zip(changed, targets) {
            if let at {
                result[at] = draft.lens
            } else {
                result.append(draft.lens)
            }
        }
        return AppWideSettings.lensEntries(result)
    }
}

/// A lens on the page and the name it is stored under, nil for a
/// lens the draft created.
struct DraftLens: Equatable {
    var lens: VisionLens
    let stored: String?
}
