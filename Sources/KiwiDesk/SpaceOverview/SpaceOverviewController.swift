import AppKit
import KiwiDeskCore

/// Opens, feeds and closes the Space overview (#4528): one picture per
/// screen over one shared model, and one small panel that holds the
/// keys. Everything of an opening goes with its close.
@MainActor
final class SpaceOverviewController: NSObject {
    /// One opening's parts.
    struct Opening {
        let model: SpaceOverviewModel
        let art: SpaceOverviewArt
        /// Nil for an opening with panels.
        let pictures: WindowPictures?
        let panels: [SpaceOverviewPanel]
        let views: [SpaceOverviewView]
        let keys: SpaceOverviewKeyPanel
        let field: SpaceOverviewField
        /// Which window shows each screen's wallpaper.
        var wallpapers: [WindowID: DisplayID] = [:]
        /// The screens whose wallpaper file is being read, and which
        /// read it is: an earlier one's answer is dropped.
        var readsWallpapers: Set<DisplayID> = []
        var wallpaperRead = 0
        /// Drawn at least once: its pictures came or the wait ended.
        var isDrawn = false
        var sink: UUID?
        var fontSet: NSObjectProtocol?
        var wants: [WindowPictures.Want] = []
    }

    let core: KiwiCore
    let handBack: PanelHandBack
    var opening: Opening?
    /// The panels of a close that still fades, by the opening's number.
    var leaving: [SpaceOverviewPanel] = []
    /// This opening's number; a timer of an earlier one finds another.
    var number = 0
    var owesRead = false
    var owesLateRead = false
    var clock: DisplayLinkDriver?
    let actWatch = JumpActWatch()
    /// Uptime seconds from which a lost keyboard is taken back a while.
    var keepsKeysFrom: TimeInterval?
    /// When the overview itself last heard a press, in uptime seconds.
    var heardInput: TimeInterval = 0
    lazy var permission = SpaceOverviewPermission(core: core)

    // Seams.
    var makePictures: () -> WindowPictures = { WindowPictures() }
    lazy var readWallpaper: (DisplayID) -> Task<WindowPicture?, Never>? = {
        [core] in core.wallpaperPicture(on: $0)
    }
    var reduceMotion: () -> Bool = { ReduceMotion.isOn }
    var heldModifiers: () -> NSEvent.ModifierFlags = {
        NSEvent.modifierFlags
    }
    var lastInput: () -> TimeInterval = {
        SpaceOverviewController.lastInputNow()
    }
    var clickHold: (NSWindow?) -> TimeInterval = {
        PanelPresence.clickHoldNow(on: $0)
    }
    var after: (TimeInterval, @escaping @MainActor () -> Void) -> Void = {
        delay,
        work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            MainActor.assumeIsolated(work)
        }
    }

    init(core: KiwiCore) {
        self.core = core
        handBack = PanelHandBack(core: core)
        super.init()
    }

    var isOpen: Bool { opening != nil }

    /// The shortcut: opens the overview, or closes it.
    func toggle() {
        isOpen ? close() : show()
    }

    func show() {
        guard opening == nil else { return }
        let standsFirst = permission.standsFirst { [weak self] in
            self?.show()
            self?.keepKeys()
        }
        if standsFirst { return }
        permission.close()
        clearLeaving()
        number += 1
        let hub = core.jumpArea()
        let model = makeModel(on: hub)
        model.open(on: screens(on: hub, model.options))
        guard !model.columns.isEmpty else { return }
        let opening = makeOpening(model)
        self.opening = opening
        wire(opening)
        model.latchOpener(heldModifiers())
        askFirst()
        prepareShelves()
        for panel in opening.panels { panel.orderFrontRegardless() }
        let current = number
        handBack.present(opening.keys) { [weak self] in
            self?.number == current && self?.isOpen == true
        }
        after(Self.pictureWait) { [weak self] in
            guard self?.number == current else { return }
            self?.draw()
        }
        after(Self.placeholderWait) { [weak self] in
            guard self?.number == current, let opening = self?.opening
            else { return }
            opening.art.showsPlaceholders = true
            opening.model.onChange()
        }
    }

    /// How long the first pictures may take before the overview shows
    /// without them, and when a window without one shows a plate.
    static let pictureWait: TimeInterval = 0.2
    static let placeholderWait: TimeInterval = 0.35

    func makeModel(on hub: PlacementID?) -> SpaceOverviewModel {
        SpaceOverviewModel(
            doors: doors(on: hub),
            options: SpaceOverviewOptions(core.appWide),
            still: reduceMotion(),
            lacksPictures: !core.triesWindowPictures()
        )
    }

    private func doors(on hub: PlacementID?) -> SpaceOverviewModel.Doors {
        SpaceOverviewModel.Doors(
            overview: { [core] in core.desktopOverview(on: hub) },
            desk: { [core] in core.spaceDesk(of: $0, focusing: $1) },
            shelf: { [core] in core.spaceShelf(of: $0) },
            picture: { [weak self] in
                $0.picture(
                    $1,
                    scale: self?.pixels(on: $2) ?? 2,
                    appearance: NSApp.effectiveAppearance,
                    among: $3
                )
            },
            landing: { [core] in core.overviewLanding($0, at: $1, in: $2) },
            preview: { [core] in
                core.overviewPreview(of: $0, at: $1, in: $2, focusing: $3)
            },
            drop: { [core] in
                core.overviewDrop($0, at: $1, in: $2, follow: false)
            },
            swapRefusal: { [core] in core.overviewSwapRefusal($0, $1) },
            swap: { [core] in core.overviewSwap($0, $1) },
            newSpace: { [core] in core.newSpaceInPlace(beside: $0) },
            newSpaceSymbol: { [core] in core.temporarySymbol }
        )
    }

    /// The screens the overview covers, from left to right.
    private func screens(
        on hub: PlacementID?,
        _ options: SpaceOverviewOptions
    ) -> [(display: DisplayID, frame: CGRect)] {
        options.covered(core.desktopOverview(on: hub).screens)
            .compactMap { screen in
                core.screen(for: screen.display).map {
                    (
                        screen.display,
                        GeometryUtils.flip(
                            $0.frame,
                            primaryHeight: GeometryUtils.primaryHeight
                        )
                    )
                }
            }
            .sorted { $0.1.midX < $1.1.midX }
    }

    // MARK: the panels

    func makeOpening(_ model: SpaceOverviewModel) -> Opening {
        let art = SpaceOverviewArt(
            mode: model.lacksPictures ? .panels : .pictures
        )
        let here = model.selection?.display ?? model.columns[0].display
        var panels: [SpaceOverviewPanel] = []
        var views: [SpaceOverviewView] = []
        for column in model.columns {
            let view = SpaceOverviewView(
                model: model,
                column: column,
                art: art,
                look: core.spaceBarLook(on: column.display),
                ringHex: core.tiler.settings.borderStyle.focusedColor,
                showsLine: column.display == here
            )
            let panel = SpaceOverviewPanel(Self.cocoa(column.frame))
            panel.contentView = view
            // Clear, not absent: the desk stays until the first draw.
            view.alphaValue = 0
            panels.append(panel)
            views.append(view)
        }
        let screen = model.column(of: here)?.frame ?? .zero
        let width = max(280, screen.width * 0.36).rounded()
        let field = SpaceOverviewField(frame: .zero)
        let keys = SpaceOverviewKeyPanel(
            Self.cocoa(
                CGRect(
                    x: (screen.midX - width / 2).rounded(),
                    y: (screen.minY + screen.height * 0.05).rounded(),
                    width: width,
                    height: SpaceOverviewField.height
                )
            )
        )
        field.screens = views
        keys.contentView = field
        keys.initialFirstResponder = field.field
        return Opening(
            model: model,
            art: art,
            pictures: art.mode == .pictures ? makePictures() : nil,
            panels: panels,
            views: views,
            keys: keys,
            field: field
        )
    }

    private static func cocoa(_ frame: CGRect) -> CGRect {
        GeometryUtils.flip(
            frame,
            primaryHeight: GeometryUtils.primaryHeight
        )
    }

    private func wire(_ opening: Opening) {
        let model = opening.model
        model.onChange = { [weak self] in self?.changed() }
        model.onClose = { [weak self] in self?.close() }
        model.onPictures = { [weak self] in
            self?.core.openPicturePermission()
        }
        model.onDeadKey = { NSSound.beep() }
        model.onAnnounce = { [weak self] in self?.announce($0) }
        model.onPick = { [weak self] in self?.pick($0) }
        opening.field.onText = { [weak model] in model?.search($0) }
        opening.keys.delegate = self
        for panel in opening.panels + [opening.keys] {
            panel.onInput = { [weak self] in self?.heardInput = $0 }
        }
        opening.keys.isComposing = { [weak field = opening.field] in
            field?.isComposing ?? false
        }
        opening.keys.onModifiers = { [weak model] in
            model?.noteModifiers($0)
        }
        opening.keys.onClose = { [weak self] in self?.close() }
        opening.keys.onKey = { [weak model] event in
            guard let model, let key = Self.key(for: event, in: model)
            else { return false }
            model.press(key, repeated: event.isARepeat)
            return true
        }
        wireActs(model)
        watch()
    }

    private func announce(_ text: String) {
        guard let keys = opening?.keys else { return }
        NSAccessibility.post(
            element: keys,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ]
        )
    }
}
