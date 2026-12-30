import Foundation

/// Profile names: the free-name suffix and the filename check.
extension ProfileManager {
    /// Next available case-insensitive name suffix (`base`, `base_1`, ...)
    /// (#53, APFS case safety).
    public func freeName(base: String) -> String {
        let taken = takenNames
        guard taken.contains(base.lowercased()) else {
            return base
        }
        var suffix = 1
        while taken.contains(
            "\(base)_\(suffix)".lowercased()
        ) {
            suffix += 1
        }
        return "\(base)_\(suffix)"
    }

    /// Whether a profile file answers to `name`, readable or not,
    /// matched case-insensitively as APFS opens it (#3807).
    func hasFile(named name: String) -> Bool {
        takenNames.contains(name.lowercased())
    }

    /// `body` on the file of `name`, a missing one answered as the
    /// unknown profile and not as the system's localized error
    /// (#4458).
    static func known<T>(
        _ name: String,
        _ body: () throws -> T
    ) throws -> T {
        do {
            return try body()
        } catch let error as CocoaError
            where error.code == .fileReadNoSuchFile
            || error.code == .fileNoSuchFile
        {
            throw ProfileError.unknown(name)
        }
    }

    /// The stored spelling of `typed`: the disk opens a file whatever
    /// its letter case, and all that is keyed by name does not (#4360).
    func storedName(_ typed: String) -> String {
        let stored = list()
        guard !stored.contains(typed) else { return typed }
        return stored.first { $0.lowercased() == typed.lowercased() }
            ?? typed
    }

    /// Every profile file's name, lower-cased as APFS matches it.
    private var takenNames: Set<String> {
        Set(list().map { $0.lowercased() })
    }

    /// The name a "Save as New Profile…" writes for `typed`:
    /// trimmed, then made free, so a taken name saves beside it
    /// and never over it; nil where it names no profile. The one
    /// home both Settings and KiwiHub ask (#2359).
    public func newProfileName(typed: String) -> String? {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isValidName(trimmed) else { return nil }
        return freeName(base: trimmed)
    }

    /// Validates profile filename boundaries (no slashes, nulls, dot-files).
    public static func isValidName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        return !trimmed.isEmpty
            && !name.contains("/")
            && !name.contains("\0")
            && !name.hasPrefix(".")
    }
}
