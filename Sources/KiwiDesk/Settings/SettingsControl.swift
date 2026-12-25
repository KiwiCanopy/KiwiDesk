import KiwiDeskCore

/// Descriptor for a searchable, revealable settings control
/// (#277). Identity is `id`, never the text: label-text `.id()`
/// churn would tear down rows holding uncommitted `@State`
/// drafts and keyboard focus mid-edit (Appearance renders
/// "Color" six times at once). Declared once in `SettingsCatalog`
/// and read by BOTH the render site and the search index — one
/// list, and it is the render path (parity-tests.md).
struct SettingsControl: Hashable, Sendable {
    private enum Label: Hashable, Sendable {
        case tuple(key: String, english: String)
        case mode(LayoutMode)
    }

    private let label: Label
    /// Surface that must be active for this control to appear in view
    /// hierarchy.
    var surface: SettingsSurface = .main
    private let instanceTag: String?
    /// A layout whose name the label interpolates at `%1$@`
    /// (#818, Family B): the mode's own name, never typed.
    let namedMode: LayoutMode?

    /// Tuple literal shape scanned by `scripts/extract-keys`.
    init(
        _ key: String,
        _ english: String,
        surface: SettingsSurface = .main,
        instance: String? = nil,
        naming mode: LayoutMode? = nil
    ) {
        self.label = .tuple(key: key, english: english)
        self.surface = surface
        self.instanceTag = instance
        self.namedMode = mode
    }

    /// Layout Defaults mode tab descriptor.
    static func layoutMode(_ mode: LayoutMode) -> SettingsControl {
        SettingsControl(mode: mode)
    }

    private init(mode: LayoutMode) {
        self.label = .mode(mode)
        self.surface = .layoutMode(mode)
        self.instanceTag = nil
        self.namedMode = nil
    }

    /// Scroll-anchor identifier for search reveal navigation.
    var id: String {
        switch label {
        case .tuple(let key, _):
            guard let instanceTag else { return key }
            return "\(instanceTag)/\(key)"
        case .mode(let mode):
            return "layout_mode/\(mode.rawValue)"
        }
    }

    /// Localization key or nil for layout mode tabs.
    var key: String? {
        switch label {
        case .tuple(let key, _): return key
        case .mode: return nil
        }
    }

    /// Resolved localized label string.
    @MainActor var text: String {
        switch label {
        case .tuple(let key, let english):
            guard let namedMode else { return L(key, english) }
            return L(key, english, namedMode.displayName)
        case .mode(let mode):
            return mode.displayName
        }
    }
}

/// Nested settings disclosure drawer descriptor linking label control to
/// children (#277).
struct SettingsDrawer<Children> {
    let control: SettingsControl
    let children: Children
    /// Whether a hit on its own title opens it too: only for a drawer
    /// whose title names its one content, not a group of rows
    /// (`LayoutPreviewFoldTests` ▸ `opensOnItsOwnTitle`).
    let opensOnOwnTitle: Bool

    init(
        _ key: String,
        _ english: String,
        surface: SettingsSurface = .main,
        instance: String? = nil,
        opensOnOwnTitle: Bool = false,
        children: Children
    ) {
        self.control = SettingsControl(
            key,
            english,
            surface: surface,
            instance: instance
        )
        self.children = children
        self.opensOnOwnTitle = opensOnOwnTitle
    }
}

extension SettingsDrawer: Sendable where Children: Sendable {}

/// Placeholder for drawers without cataloged children (#277).
struct SettingsNoChildren: Sendable {}

extension SettingsDrawer where Children == SettingsNoChildren {
    init(
        _ key: String,
        _ english: String,
        surface: SettingsSurface = .main,
        instance: String? = nil
    ) {
        self.init(
            key,
            english,
            surface: surface,
            instance: instance,
            children: SettingsNoChildren()
        )
    }
}

/// Type-erased drawer interface for reflection and auto-expansion.
protocol AnySettingsDrawer {
    var control: SettingsControl { get }
    var childContainer: Any { get }
    var opensOnOwnTitle: Bool { get }
}

extension SettingsDrawer: AnySettingsDrawer {
    var childContainer: Any { children }
}

extension AnySettingsDrawer {
    /// Control IDs of all descendants within this drawer.
    var childIDs: Set<String> {
        Set(
            SettingsControlIndex.entries(in: childContainer)
                .map { $0.control.id }
        )
    }

    /// Whether the drawer must expand to reveal `target`. True
    /// only for an INTERIOR control — a direct hit on the drawer's
    /// own label deliberately does not expand it (part-1 design
    /// call, do not relitigate), save where the drawer declares
    /// `opensOnOwnTitle` (#4152 ▸ lane 7).
    func shouldExpand(revealing target: String?) -> Bool {
        guard let target else { return false }
        if opensOnOwnTitle, target == control.id { return true }
        return childIDs.contains(target)
    }
}

/// Catalog entry metadata emitted by reflection walker (`parity-tests.md`).
struct SettingsIndexEntry {
    let control: SettingsControl
    let parent: SettingsControl?
    let propertyPath: [String]
}

/// Reflection walker over `SettingsCatalog` declarations.
enum SettingsControlIndex {
    static func entries(in container: Any) -> [SettingsIndexEntry] {
        var out: [SettingsIndexEntry] = []
        for child in Mirror(reflecting: container).children {
            let name = child.label ?? ""
            if let control = child.value as? SettingsControl {
                out.append(
                    SettingsIndexEntry(
                        control: control,
                        parent: nil,
                        propertyPath: [name]
                    )
                )
            } else if let drawer = child.value as? AnySettingsDrawer {
                out.append(
                    SettingsIndexEntry(
                        control: drawer.control,
                        parent: nil,
                        propertyPath: [name]
                    )
                )
                for sub in entries(in: drawer.childContainer) {
                    out.append(
                        SettingsIndexEntry(
                            control: sub.control,
                            parent: drawer.control,
                            propertyPath: [name] + sub.propertyPath
                        )
                    )
                }
            }
        }
        return out
    }

    /// Stored members `entries(in:)` did NOT enumerate. Always
    /// empty for a well-formed catalog; the guard fails loudly
    /// otherwise, so a member shape the enumerator drops becomes
    /// a test failure instead of a rendered-but-unsearchable hole.
    /// (A computed `var` is invisible to `Mirror`; a source scan
    /// guards that separately.)
    static func unenumerated(in container: Any) -> [String] {
        var out: [String] = []
        for child in Mirror(reflecting: container).children {
            let name = child.label ?? "<unnamed>"
            if child.value is SettingsControl { continue }
            if let drawer = child.value as? AnySettingsDrawer {
                out += unenumerated(in: drawer.childContainer)
                    .map { "\(name).\($0)" }
            } else {
                out.append(name)
            }
        }
        return out
    }
}
