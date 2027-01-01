//===----------------------------------------------------------------------===//
// ThemedBackground — panel fills that follow the app's light/dark choice.
//
// `Color(nsColor:)` dynamic colors are resolved once and are not redrawn when
// only the AppKit appearance changes, so switching themes left white cards in
// dark mode. These fills read SwiftUI's `colorScheme`, which the theme
// switcher updates, so every switch redraws them.
//===----------------------------------------------------------------------===//

import SwiftUI

extension View {
    /// Card or chart fill (formerly `controlBackgroundColor`).
    func surfaceBackground(cornerRadius: CGFloat = 0) -> some View {
        modifier(ThemedBackground(role: .surface, cornerRadius: cornerRadius))
    }

    /// List, log, or terminal fill (formerly `textBackgroundColor`).
    func contentBackground() -> some View {
        modifier(ThemedBackground(role: .content, cornerRadius: 0))
    }
}

private struct ThemedBackground: ViewModifier {
    enum Role { case surface, content }

    let role: Role
    let cornerRadius: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let fill = fillColor
        if cornerRadius > 0 {
            content.background(fill, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            content.background(fill)
        }
    }

    private var fillColor: Color {
        switch role {
        case .surface: MackerTheme.surface(colorScheme)
        case .content: colorScheme == .dark
            ? Color(red: 0.11, green: 0.12, blue: 0.13)
            : Color(red: 0.985, green: 0.987, blue: 0.990)
        }
    }
}
