import KiwiDeskCore
import SwiftUI

/// The general gaps (`GapsBordersGates`, #68 §3.14): each group a
/// number or the focus border's width (#4608), its edges in a drawer.
struct GapsEditor: View {
    @ObservedObject var model: SettingsModel
    @State private var outerExpanded = false
    @State private var innerExpanded = false

    /// Drawers catalog declarations for gap edge controls.
    private var perEdge: SettingsDrawer<GapEdgeControls> {
        SettingsCatalog.gapsAndBorders.gapsPerEdge
    }

    private var perAxis: SettingsDrawer<GapAxisControls> {
        SettingsCatalog.gapsAndBorders.gapsPerAxis
    }

    private var gates: GapsBordersGates {
        GapsBordersGates(settings: model.config.settings)
    }

    private var style: BorderStyle { model.config.settings.borderStyle }

    /// The gaps in force, which the picture and every slider show.
    private var gaps: Gaps { model.config.settings.gaps(for: nil) }

    var body: some View {
        SettingsSection(
            SettingsCatalog.gapsAndBorders.gapsCard,
            help: GapsBordersGateHelp.followingGaps
        ) {
            GapsDiagram(outer: gaps.outer, inner: gaps.inner, border: style)
                .padding(.bottom, 4)
            // A look writes the gaps and the ring's shape (#1739).
            CrossReferenceRow(
                prose: Self.lookReference,
                linkTitle: SettingsDestination.looks.title,
                destination: .looks
            )
            group(.outer) {
                SettingsDisclosure(
                    perEdge,
                    chrome: .attached,
                    isExpanded: $outerExpanded,
                    scrollHoisted: true,
                    locked: gates.followersDiffer(for: .gaps(.outer))
                ) {
                    edges(of: .outer) {
                        edge(
                            perEdge.children.edgeTop,
                            \.outer.top,
                            \.outer.top
                        )
                        edge(
                            perEdge.children.edgeBottom,
                            \.outer.bottom,
                            \.outer.bottom
                        )
                        edge(
                            perEdge.children.edgeLeft,
                            \.outer.left,
                            \.outer.left
                        )
                        edge(
                            perEdge.children.edgeRight,
                            \.outer.right,
                            \.outer.right
                        )
                    }
                }
            }
            Divider()
            group(.inner) {
                SettingsDisclosure(
                    perAxis,
                    chrome: .attached,
                    isExpanded: $innerExpanded,
                    scrollHoisted: true,
                    locked: gates.followersDiffer(for: .gaps(.inner))
                ) {
                    edges(of: .inner) {
                        edge(
                            perAxis.children.axisHorizontal,
                            \.inner.horizontal,
                            \.inner.horizontal
                        )
                        edge(
                            perAxis.children.axisVertical,
                            \.inner.vertical,
                            \.inner.vertical
                        )
                    }
                }
            }
        }
    }

    private func group<Drawer: View>(
        _ group: GapGroup,
        @ViewBuilder drawer: () -> Drawer
    ) -> some View {
        GapGroupRows(
            group: group,
            setting: $model.config.settings.gapsGlobal,
            saved: model.diffBaseline.settings.gapsGlobal,
            style: style,
            details: drawer
        )
    }

    /// A drawer's rows, greyed on the result while the group follows
    /// the border; the drawer's own label stays live.
    private func edges<Rows: View>(
        of group: GapGroup,
        @ViewBuilder rows: () -> Rows
    ) -> some View {
        VStack(alignment: .leading, spacing: 6, content: rows)
            .padding(.top, 4)
            .modifier(
                GreyOut(
                    active: model.config.settings.gapsGlobal
                        .follows(group)
                )
            )
    }

    private func edge(
        _ control: SettingsControl,
        _ shown: KeyPath<Gaps, CGFloat>,
        _ stored: WritableKeyPath<GapSetting, CGFloat>
    ) -> some View {
        GapRow(
            control: control,
            value: Binding(
                get: { gaps[keyPath: shown] },
                set: {
                    model.config.settings.gapsGlobal[keyPath: stored] = $0
                }
            )
        )
    }
}

/// Slider row for individual gap dimensions (`SettingsDisclosure`, #277).
private struct GapRow: View {
    let control: SettingsControl
    @Binding var value: CGFloat

    var body: some View {
        row.searchAnchored(control)
    }

    private var row: some View {
        SettingsRowShape {
            SettingsRowLabel(label: control.text)
        } control: {
            HStack {
                SettingsSlider(
                    value: Binding(
                        get: { Double(value) },
                        set: { value = CGFloat($0) }
                    ),
                    range: 0...100,
                    step: 1,
                    label: control.text,
                    spokenValue: "\(Int(value)) pt"
                )
                Text("\(Int(value)) pt")
                    .settingsReadout()
                    .frame(
                        width: SettingsMetrics.readoutColumn,
                        alignment: .trailing
                    )
                    .foregroundStyle(.secondary)
                    .font(.body.monospacedDigit())
            }
        }
    }
}
