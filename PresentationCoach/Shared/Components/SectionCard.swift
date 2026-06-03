import SwiftUI

/// A reusable card container used throughout the app.
/// Wraps content with consistent padding, background colour, and rounded corners.
struct SectionCard<Content: View>: View {
    var cornerRadius: CGFloat = 12
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(14)
            .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: cornerRadius))
    }
}
