import Foundation

// Census of all enum types accepted by command API arguments
// (#1033), declared centrally so one file answers "what enums
// does the API expose". `CaseIterable` stays at each enum's own
// declaration — Swift synthesizes `allCases` only there.

extension KiwiNotification: APIChoiceType {}
extension LogExport.Choice: APIChoiceType {}
extension LookWallpaperSource: APIChoiceType {}
extension SharedLookKeep: APIChoiceType {}
extension SettingsPage: APIChoiceType {}
extension AppearanceChoice: APIChoiceType {}

extension Direction: APIChoiceType {}
extension NeighborPlace: APIChoiceType {}
extension StickyReachOverride: APIChoiceType {}
extension LayoutMode: APIChoiceType {}
extension MinWindowSizes.Layout: APIChoiceType {}
extension SpaceScope: APIChoiceType {}
extension SpawnPlacement: APIChoiceType {}
extension MouseResizeMode: APIChoiceType {}
extension FloatPlacement: APIChoiceType {}
extension SizePolicy: APIChoiceType {}
extension QuitLayoutStyle: APIChoiceType {}
extension SpaceHistoryKind: APIChoiceType {}
extension FocusWrap: APIChoiceType {}
extension SettingReach: APIChoiceType {}
extension SpaceTransition: APIChoiceType {}
extension ModeCycleDirection: APIChoiceType {}
extension HyperSourceKey: APIChoiceType {}
extension MaximizeAxis: APIChoiceType {}
extension MaximizeAnchor: APIChoiceType {}
extension ScreenShape: APIChoiceType {}
extension GestureInput: APIChoiceType {}
extension GestureFamily: APIChoiceType {}

extension BspParams.Strategy: APIChoiceType {}
extension ScrollingParams.Anchor: APIChoiceType {}
extension ScrollingParams.Orientation: APIChoiceType {}
extension StackParams.Orientation: APIChoiceType {}
extension StackParams.StackPosition: APIChoiceType {}
extension GridParams.GridType: APIChoiceType {}
extension GridParams.SplitDirection: APIChoiceType {}
extension MonocleParams.Orientation: APIChoiceType {}
extension MonocleParams.HideStyle: APIChoiceType {}
extension TrackParams.Axis: APIChoiceType {}
extension TrackParams.NewWindowTrack: APIChoiceType {}
extension ScrollingParams.NewWindow: APIChoiceType {}

// `SpaceBarStyle` and `KiwiShelf` spell their vocabulary as
// typealiases of these, so conforming the `AppBarStyle` types
// covers all three.
extension AppBarEdge: APIChoiceType {}
extension KiwiShelf.Order: APIChoiceType {}
extension KiwiShelf.RevealStyle: APIChoiceType {}
extension KiwiShelf.MaximizedVisibility: APIChoiceType {}
extension KiwiShelf.MenuBarIcon: APIChoiceType {}
extension AppBarStyle.BarAlignment: APIChoiceType {}
extension AppBarStyle.BackgroundStyle: APIChoiceType {}
extension AppBarStyle.BackgroundFit: APIChoiceType {}
extension AppBarStyle.ActiveIndicator: APIChoiceType {}
extension BarAppIconSource: APIChoiceType {}
extension SpaceBarStyle.InactiveContent: APIChoiceType {}
extension SpaceBarStyle.ItemLabel: APIChoiceType {}
extension ShelfVisibility: APIChoiceType {}

extension BorderStyle.CornerStyle: APIChoiceType {}
extension BorderStyle.DrawOrder: APIChoiceType {}
extension ScrollInput: APIChoiceType {}
extension ModifierDragStart: APIChoiceType {}
extension ScreenAreaCut.Axis: APIChoiceType {}
extension ClipboardSettings.RemoveAfter: APIChoiceType {}
