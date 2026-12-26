import KiwiDeskCore
import SwiftUI

/// The chip strip atop Settings ▸ KiwiVision (#2103 rulings 29,
/// 48, 50, 54): Default, a thin rule, each lens, and `+`. Past the
/// card's width the chips scroll and `+` stays (#4152). The selection
/// parks on `nav`.
struct KiwiVisionLensStrip: View {
    @ObservedObject var model: SettingsModel
    @State private var adding: NameEditRequest?
    /// Each chip's drawn size, which the strip's run reads.
    @State private var chipSizes: [String: CGSize] = [:]
    @FocusState private var focusedChip: String?

    private static let gap: CGFloat = 6
    /// Room past the end chips for a focus ring, inside the clip.
    private static let ringRoom: CGFloat = 4
    /// Default's key beside the lens names, which are never empty.
    private static let defaultKey = ""

    private var selected: String {
        model.nav.kiwiVisionLensSelection(in: model.draftLenses)
            ?? Self.defaultKey
    }

    var body: some View {
        let names = [Self.defaultKey] + model.draftLenses.map(\.name)
        // `+` follows the last chip while the chips fit, and pins to
        // the trailing edge once they scroll, as Shortcuts' layers do.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Self.gap) {
                chipLine(names).padding(.top, SettingsTheme.hoverTopRoom)
                addChip.padding(.top, SettingsTheme.hoverTopRoom)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .top, spacing: Self.gap) {
                strip(names)
                addChip.padding(.top, SettingsTheme.hoverTopRoom)
            }
        }
        .searchAnchored(SettingsCatalog.kiwiVision.lenses)
        .help(KiwiVisionLensWords.lensesHelp)
        .onAppear(perform: takeAddRequest)
        .onChange(of: model.nav.kiwiVisionAddRequested) {
            takeAddRequest()
        }
    }

    private func strip(_ names: [String]) -> some View {
        SidewaysStrip(
            run: .measured(
                names,
                sizes: chipSizes,
                gap: Self.gap,
                endRoom: Self.ringRoom
            ),
            followed: followed(in: names)
        ) {
            chipLine(names)
        }
    }

    private func followed(in names: [String]) -> StripFollow<String>? {
        .named(focused: focusedChip, else: selected, in: names)
    }

    private func chipLine(_ names: [String]) -> some View {
        HStack(spacing: Self.gap) {
            ForEach(names, id: \.self) { name in
                chip(name).id(name)
            }
        }
    }

    /// One chip, measured whole: Default's carries the rule after it.
    private func chip(_ name: String) -> some View {
        HStack(spacing: Self.gap) {
            if name == Self.defaultKey {
                defaultChip
                    .focused($focusedChip, equals: name)
                Rectangle()
                    .fill(SettingsTheme.hairlineSubtle)
                    .frame(width: 1, height: 16)
                    .padding(.horizontal, 2)
                    .accessibilityHidden(true)
            } else {
                lensChip(name)
                    .focused($focusedChip, equals: name)
            }
        }
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            chipSizes[name] = $0
        }
    }

    private var defaultChip: some View {
        ShortcutLayerChip(
            name: KiwiVisionLensWords.defaultName,
            selected: selected == Self.defaultKey
        ) { model.nav.kiwiVisionLens = nil }
    }

    private func lensChip(_ name: String) -> some View {
        KiwiVisionLensChip(
            name: name,
            empty: model.draftLenses.first { $0.name == name }?
                .apps.isEmpty ?? true,
            selected: selected == name
        ) { model.nav.kiwiVisionLens = name }
    }

    /// KiwiHub's New Lens… lands here asking for the add popover
    /// (#2359 ruling 4): opened once, where the add is not greyed,
    /// a turn later so a page drawn this pass has its anchor.
    private func takeAddRequest() {
        guard model.nav.kiwiVisionAddRequested else { return }
        model.nav.kiwiVisionAddRequested = false
        guard addReason == nil else { return }
        DispatchQueue.main.async { openAdd() }
    }

    /// The add popover, as the `+` and a landing open it.
    private func openAdd() {
        adding = NameEditRequest(seed: "", subject: "")
    }

    private var addReason: String? {
        KiwiVisionGates(guiManaged: model.guiManaged)
            .inertReason(for: .kiwiVision(.lenses))
            .map(KiwiVisionGates.sentence(for:))
    }

    private var addChip: some View {
        Button(action: openAdd) {
            Image(systemName: "plus")
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .choiceChip(edged: false)
        }
        .buttonStyle(.plain)
        // A Lua-owned setup defines its lenses in init.lua; the
        // chips stay live, the add greys with its reason.
        .disabled(addReason != nil)
        .help(addReason ?? KiwiVisionLensWords.newLens)
        .accessibilityLabel(KiwiVisionLensWords.newLens)
        .accessibilityHint(addReason ?? "")
        .popover(item: $adding, arrowEdge: .bottom) { request in
            NameEditPopover(
                seed: request.seed,
                placeholder: KiwiVisionLensWords.lensName,
                confirmLabel: { _ in KiwiVisionLensWords.add },
                isValid: { model.lensNameRefusal($0) == nil },
                problem: {
                    model.lensNameRefusal($0)
                        .flatMap(KiwiVisionLensWords.refusal)
                }
            ) { typed in
                guard model.addLens(named: typed) == nil else { return }
                adding = nil
                model.nav.kiwiVisionLens = AppWideSettings.lensName(typed)
            }
            .settingsPopoverChrome()
        }
    }
}

/// A lens's chip: an empty lens stays a live button — the page is
/// where it is filled — greyed by its lighter label and a leading
/// dashed circle, never by hue alone (ruling 50).
struct KiwiVisionLensChip: View {
    let name: String
    let empty: Bool
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if empty {
                    Image(systemName: "circle.dashed")
                        .font(.caption)
                        .accessibilityHidden(true)
                }
                Text(name).lineLimit(1)
            }
            .font(.callout)
            // An empty lens's label is the lighter ink, chosen or not
            // (#2103 ruling 50); a full one takes the surface's.
            .modifier(EmptyLensInk(empty: empty, selected: selected))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .choiceChip(selected: selected)
        }
        .buttonStyle(.plain)
        .help(empty ? KiwiVisionLensWords.noApps(name) : "")
        .accessibilityLabel(name)
        .accessibilityValue(empty ? KiwiVisionLensWords.noApps(name) : "")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// The lighter label of an empty lens: `ink2`, or the accent's own
/// secondary ink once chosen; nothing for a full lens.
private struct EmptyLensInk: ViewModifier {
    let empty: Bool
    let selected: Bool

    func body(content: Content) -> some View {
        if empty {
            content.foregroundStyle(
                selected
                    ? SettingsTheme.accentInkSecondary : SettingsTheme.ink2
            )
        } else {
            content
        }
    }
}
