import SwiftUI

extension View {
    /// Writes into `width` the width this vertical `ScrollView` is
    /// given. Content too wide for the page widens the scroll view, so
    /// the frame keeps the reading at the page's own width (#4152).
    func scrollPageWidth(_ width: Binding<CGFloat?>) -> some View {
        frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                width.wrappedValue = $0
            }
    }
}
