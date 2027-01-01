//===----------------------------------------------------------------------===//
// StatusBadge — a colored pill showing a container's runtime status.
//===----------------------------------------------------------------------===//

import SwiftUI
import ContainerBackend

/// A colored pill for a container status.
struct StatusBadge: View {
    let status: RuntimeStatus

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(status.rawValue.capitalized)
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.14), in: Capsule())
        .foregroundStyle(color)
    }

    private var color: Color {
        switch status {
        case .running: .green
        case .stopped: .secondary
        case .stopping: .orange
        case .unknown: .secondary
        }
    }
}

/// A colored dot for a container status (used in compact rows).
struct StatusDot: View {
    let status: RuntimeStatus

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .overlay(
                Circle()
                    .strokeBorder(color.opacity(0.25), lineWidth: 3)
                    .padding(-2)
            )
    }

    private var color: Color {
        switch status {
        case .running: .green
        case .stopped: Color.secondary.opacity(0.7)
        case .stopping: .orange
        case .unknown: .secondary
        }
    }
}
