import SwiftUI

/// How much room the text above the water takes.
struct HeadlineHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension View {
    /// Lets the sea make room for this text.
    func reportsHeadlineHeight() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: HeadlineHeight.self, value: proxy.size.height)
            }
        }
    }
}
