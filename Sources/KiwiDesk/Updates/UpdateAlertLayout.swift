import AppKit
import SwiftUI

/// The macOS alert's layout for the update states that hold one
/// line (#1849, #3903, #3937): the app icon, the title, what sits
/// under it, then full-width buttons stacked — on the update
/// windows' card, with no footer bar.
struct UpdateAlertLayout<Below: View, Buttons: View>: View {
    let title: String
    @ViewBuilder let below: () -> Below
    @ViewBuilder let buttons: () -> Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(SettingsTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                below()
            }
            .padding(.horizontal, 6)
            VStack(spacing: 6) { buttons() }
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .frame(width: UpdateWindowMetrics.alertWidth)
        .updateWindowGround()
        // No title bar is drawn, so the content starts at the top.
        .ignoresSafeArea(.container, edges: .top)
    }
}
