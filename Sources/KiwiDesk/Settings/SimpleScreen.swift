import KiwiDeskCore
import SwiftUI

/// Simple's one page (#2737, #2777): KiwiHub, Look, the speed
/// preset (#3238), a card per Space, Open applications and the Mac
/// Checklist's open essentials (#3290), ended by the support strip
/// and Home's footer, in one centred column at every width. Simple
/// owns
/// layout only — every control it draws is Advanced's own.
struct SimpleScreen: View {
    @ObservedObject var model: SettingsModel
    /// The one top gutter, Home's (#1536).
    private static let topGutter: CGFloat = 24
    /// The column's widest, and the room it keeps from the window's
    /// edges below that (#2777 ruling 1).
    static let columnCap: CGFloat = 1120
    static let sideRoom: CGFloat = 40

    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
                page(geo)
                    .onAppear { landOnChecklist(proxy) }
                    .onChange(of: model.nav.simpleChecklistLanding) {
                        landOnChecklist(proxy)
                    }
            }
        }
        // A row or tile removed under the pointer sends no leave, so
        // a hover must not outlive the page (gui-swiftui.md).
        .onDisappear { model.nav.simpleHover = nil }
    }

    private func page(_ geo: GeometryProxy) -> some View {
        ScrollView {
            ArrivalColumn(spacing: 20) {
                // First: it teaches the keys the tour taught,
                // before any control (ui-designer, #2737).
                SimpleKiwiHubKeys(model: model)
                SimpleLookCard(model: model)
                SimpleAnimationsCard(model: model)
                SimpleSpacesCard(model: model)
                SimpleShortcutCards(model: model)
                SimpleMacChecklist(model: model)
                HomeSupportStrip(model: model)
            }
            .frame(
                width: max(
                    0,
                    min(
                        Self.columnCap,
                        geo.size.width - 2 * Self.sideRoom
                    )
                )
            )
            // The strip's footer reaches the window's bottom
            // inset, as on Home.
            .frame(
                minHeight: geo.size.height - Self.topGutter
                    - SettingsMetrics.savePillClearance,
                alignment: .top
            )
            .padding(.bottom, SettingsMetrics.savePillClearance)
            .padding(.top, Self.topGutter)
            .frame(maxWidth: .infinity)
        }
    }

    /// The tour's landing (#3290): the checklist block at the top,
    /// once, then the request is spent.
    private func landOnChecklist(_ proxy: ScrollViewProxy) {
        guard model.nav.simpleChecklistLanding else { return }
        model.nav.simpleChecklistLanding = false
        // Next turn, once the page has laid out what it scrolls.
        DispatchQueue.main.async {
            proxy.scrollTo(SimpleMacChecklist.anchor, anchor: .top)
        }
    }
}
