//===----------------------------------------------------------------------===//
// DashboardView — resource overview + quick actions.
//===----------------------------------------------------------------------===//

import SwiftUI
import ContainerBackend

/// The landing screen: daemon status, resource usage, and quick actions.
struct DashboardView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                resourceCards
                DashboardChartsView()
                    .padding(MackerTheme.cardPadding)
                    .mackerCard()
                recentContainers
            }
            .padding(MackerTheme.pagePadding)
        }
        .pageCanvas()
        .navigationTitle("Dashboard")
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Overview")
                    .font(.title.weight(.semibold))
                Text("Local containers, images, and runtime health.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            RuntimeStatusPill(isRunning: state.isDaemonRunning)
                .padding(.trailing, 4)
            if state.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }

    private var resourceCards: some View {
        HStack(spacing: 14) {
            ResourceCard(
                title: "Containers",
                value: "\(state.runningCount) / \(state.containers.count)",
                subtitle: "running / total",
                systemImage: "shippingbox",
                color: MackerTheme.accent
            )
            ResourceCard(
                title: "Images",
                value: "\(state.images.count)",
                subtitle: "stored locally",
                systemImage: "photo.on.rectangle",
                color: Color(red: 0.45, green: 0.38, blue: 0.78)
            )
            ResourceCard(
                title: "Volumes",
                value: "\(state.volumes.count)",
                subtitle: "named volumes",
                systemImage: "externaldrive",
                color: Color(red: 0.82, green: 0.48, blue: 0.18)
            )
            ResourceCard(
                title: "Networks",
                value: "\(state.networks.count)",
                subtitle: "networks",
                systemImage: "network",
                color: Color(red: 0.18, green: 0.55, blue: 0.62)
            )
        }
    }

    private var recentContainers: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Containers")
                .font(.headline)
            if state.containers.isEmpty {
                EmptyStateView(
                    systemImage: "shippingbox",
                    title: "No containers",
                    message: "Run a container from the Containers tab, or use `docker run` from the CLI."
                )
                .frame(height: 220)
            } else {
                Table(state.containers) {
                    TableColumn("Name") { container in
                        HStack(spacing: 8) {
                            StatusDot(status: container.status)
                            Text(container.id)
                                .font(.body.weight(.medium))
                        }
                    }
                    TableColumn("Image") { container in
                        Text(container.configuration.image.reference)
                            .foregroundStyle(.secondary)
                    }
                    TableColumn("Status") { container in
                        StatusBadge(status: container.status)
                    }
                }
                .frame(minHeight: 200)
            }
        }
        .padding(MackerTheme.cardPadding)
        .mackerCard()
    }
}

/// A compact stat card used on the dashboard.
struct ResourceCard: View {
    let title: String
    let value: String
    let subtitle: String
    let systemImage: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                IconBadge(systemImage: systemImage, color: color, size: 30)
                Spacer()
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 26, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .mackerCard()
    }
}
