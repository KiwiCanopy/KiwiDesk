import AppKit
import KiwiDeskCore
import SwiftUI

/// The button that leads a tour page on, the one home of Continue:
/// each page's stands where the last page's stood, so it refuses
/// the rest of the press that brought the page up (#3963).
struct OnboardingContinueButton: View {
    let model: OnboardingModel
    /// The closing page's own words; Continue where nil.
    var title: String?
    let action: () -> Void

    var body: some View {
        Button(title ?? L("onboarding.continue", "Continue")) {
            model.goOn(on: NSApp.currentEvent, action)
        }
        .kiwiProminentButton()
        .keyboardShortcut(.defaultAction)
    }
}
