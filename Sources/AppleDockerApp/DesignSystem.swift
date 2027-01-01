//===----------------------------------------------------------------------===//
// DesignSystem — shared colors, spacing, and chrome for the Macker GUI.
//
// Light and dark fills follow SwiftUI's colorScheme so theme switches redraw
// custom surfaces. Accent is a cool teal, used for tint, badges, and charts.
//===----------------------------------------------------------------------===//

import SwiftUI

enum MackerTheme {
    static let accent = Color(red: 0.08, green: 0.48, blue: 0.54)
    static let accentMuted = Color(red: 0.08, green: 0.48, blue: 0.54).opacity(0.14)

    static let radiusCard: CGFloat = 14
    static let radiusControl: CGFloat = 9
    static let pagePadding: CGFloat = 24
    static let cardPadding: CGFloat = 16

    static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.07, green: 0.08, blue: 0.09)
            : Color(red: 0.93, green: 0.94, blue: 0.95)
    }

    static func rail(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.10, green: 0.12, blue: 0.13)
            : Color(red: 0.16, green: 0.22, blue: 0.24)
    }

    static func railText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.92) : Color.white.opacity(0.94)
    }

    static func railMuted(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.55) : Color.white.opacity(0.62)
    }

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.145, green: 0.155, blue: 0.168)
            : Color.white
    }

    static func surfaceRaised(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.175, green: 0.185, blue: 0.198)
            : Color(red: 0.975, green: 0.978, blue: 0.982)
    }

    static func hairline(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.07)
    }

    static func shadow(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.black.opacity(0.35) : Color.black.opacity(0.06)
    }
}

extension View {
    /// Page fill behind dashboard, lists, and settings.
    func pageCanvas() -> some View {
        modifier(PageCanvasModifier())
    }

    /// Elevated card with hairline and a light shadow.
    func mackerCard(cornerRadius: CGFloat = MackerTheme.radiusCard) -> some View {
        modifier(MackerCardModifier(cornerRadius: cornerRadius))
    }

    /// Compact toolbar strip used above tables and editors.
    func listToolbarChrome() -> some View {
        modifier(ListToolbarChromeModifier())
    }
}

private struct PageCanvasModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(MackerTheme.canvas(colorScheme))
    }
}

private struct MackerCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(MackerTheme.surface(colorScheme), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(MackerTheme.hairline(colorScheme))
            )
            .shadow(color: MackerTheme.shadow(colorScheme), radius: 10, y: 3)
    }
}

private struct ListToolbarChromeModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(MackerTheme.surface(colorScheme))
    }
}

/// Small rounded icon used on cards, empty states, and the sidebar brand.
struct IconBadge: View {
    let systemImage: String
    var color: Color = MackerTheme.accent
    var size: CGFloat = 32

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// Runtime reachability shown as a compact pill.
struct RuntimeStatusPill: View {
    let isRunning: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(isRunning ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
            Text(isRunning ? "Runtime running" : "Runtime unreachable")
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(isRunning ? Color.green : Color.orange)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background((isRunning ? Color.green : Color.orange).opacity(0.12), in: Capsule())
    }
}

/// Compact search field used in page headers.
struct MackerSearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: MackerTheme.radiusControl, style: .continuous))
    }
}

/// Standard page heading with optional trailing actions.
struct PageChrome<Actions: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                if let subtitle {
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            actions()
        }
        .padding(.horizontal, MackerTheme.pagePadding)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }
}

extension PageChrome where Actions == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.actions = { EmptyView() }
    }
}

/// Title + optional subtitle used at the top of dashboard-style pages.
struct PageHeader: View {
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title.weight(.semibold))
                if let subtitle {
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let trailing {
                trailing
            }
        }
    }
}

/// Horizontal grid drawn behind sparklines.
struct ChartGrid: View {
    var lines: Int = 3
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            Path { path in
                guard lines > 0 else { return }
                for index in 0...lines {
                    let y = geo.size.height * CGFloat(index) / CGFloat(lines)
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geo.size.width, y: y))
                }
            }
            .stroke(MackerTheme.hairline(colorScheme), lineWidth: 1)
        }
    }
}
