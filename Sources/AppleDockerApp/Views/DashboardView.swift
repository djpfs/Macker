//===----------------------------------------------------------------------===//
// DashboardView — command center for runtime, resources, and cleanup.
//===----------------------------------------------------------------------===//

import SwiftUI
import ContainerBackend

/// The landing screen: runtime health, resource usage, charts, and cleanup.
struct DashboardView: View {
    @Environment(AppState.self) private var state
    @State private var confirmRuntimeUpgrade = false
    @State private var confirmPruneAll = false
    @State private var confirmBuilder = false
    @State private var confirmFull = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageChrome(
                    title: "Dashboard",
                    subtitle: "Runtime, resources, and cleanup in one place."
                ) {
                    if state.isRefreshing {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                .padding(.horizontal, -MackerTheme.pagePadding)
                .padding(.top, -MackerTheme.pagePadding)

                runtimeBanner
                resourceCards
                HStack(alignment: .top, spacing: 16) {
                    DashboardChartsView()
                        .padding(MackerTheme.cardPadding)
                        .mackerCard()
                    storageCard
                        .frame(width: 280)
                }
                recentContainers
            }
            .padding(MackerTheme.pagePadding)
        }
        .pageCanvas()
        .task { await state.checkRuntimeVersions() }
        .confirmationDialog(
            runtimeInstallTitle,
            isPresented: $confirmRuntimeUpgrade,
            titleVisibility: .visible
        ) {
            Button(state.runtimeInstalled == nil ? "Install" : "Upgrade") {
                Task { @MainActor in await state.upgradeRuntime() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Downloads Apple's signed installer for container \(RuntimeVersion.recommended), verifies its SHA-256 checksum, and installs it. You will be asked for your administrator password.")
        }
    }

    private var runtimeInstallTitle: String {
        state.runtimeInstalled == nil
            ? "Install container \(RuntimeVersion.recommended)?"
            : "Upgrade container to \(RuntimeVersion.recommended)?"
    }

    private var runtimeBanner: some View {
        let installed = state.runtimeInstalled
        let recommended = RuntimeVersion.recommended
        let needsInstall = installed == nil || (installed.map { RuntimeVersion.isOlder($0, than: recommended) } ?? true)

        return HStack(alignment: .center, spacing: 16) {
            IconBadge(
                systemImage: state.isDaemonRunning ? "checkmark.circle.fill" : "externaldrive.badge.exclamationmark",
                color: state.isDaemonRunning ? .green : .orange,
                size: 42
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(state.isDaemonRunning ? "Runtime is ready" : "Runtime needs attention")
                    .font(.headline)
                Text(runtimeDetail(installed: installed, recommended: recommended))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if state.isCheckingRuntime || state.isUpgradingRuntime {
                ProgressView()
                    .controlSize(.small)
            }
            Button("Check") {
                Task { @MainActor in await state.checkRuntimeVersions() }
            }
            .buttonStyle(.bordered)
            .disabled(state.isCheckingRuntime || state.isUpgradingRuntime)
            if needsInstall {
                Button(installed == nil ? "Install \(recommended)" : "Upgrade to \(recommended)") {
                    confirmRuntimeUpgrade = true
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.isUpgradingRuntime)
            }
        }
        .padding(18)
        .mackerCard()
    }

    private func runtimeDetail(installed: String?, recommended: String) -> String {
        if state.isUpgradingRuntime {
            return "Updating runtime. The daemon restarts afterwards."
        }
        if let error = state.runtimeLatestError, state.runtimeLatest == nil {
            if let installed {
                return "Installed \(installed). Recommended \(recommended). Latest release could not be checked: \(error)"
            }
            return "apple/container is not installed. Install \(recommended) to run containers."
        }
        if let installed {
            if let latest = state.runtimeLatest {
                return "Installed \(installed). Recommended \(recommended). Latest \(latest)."
            }
            return "Installed \(installed). Recommended \(recommended)."
        }
        if let latest = state.runtimeLatest {
            return "apple/container is not installed. Install \(recommended) to run containers. Latest release is \(latest)."
        }
        return "apple/container is not installed. Install \(recommended) to run containers."
    }

    private var resourceCards: some View {
        HStack(spacing: 14) {
            ResourceCard(
                title: "Containers",
                value: "\(state.runningCount)",
                subtitle: "\(state.containers.count) total",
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
                subtitle: "available",
                systemImage: "network",
                color: Color(red: 0.18, green: 0.55, blue: 0.62)
            )
        }
    }

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Storage")
                .font(.headline)
            storageRow("Total", state.diskUsage.totalSize)
            storageRow("Images", state.diskUsage.imagesSize)
            storageRow("Containers", state.diskUsage.containersSize)
            storageRow("Volumes", state.diskUsage.volumesSize)
            storageRow("Reclaimable", state.diskUsage.reclaimableSize)
            Divider()
            VStack(spacing: 8) {
                cleanupButton("Prune unused images") {
                    Task { @MainActor in await state.pruneImages(all: false) }
                }
                cleanupButton("Prune all images") { confirmPruneAll = true }
                cleanupButton("Delete build cache") { confirmBuilder = true }
                cleanupButton("Full cleanup", destructive: true) { confirmFull = true }
            }
            if state.isCleaning {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Cleaning up...")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(MackerTheme.cardPadding)
        .mackerCard()
        .confirmationDialog("Prune all images?", isPresented: $confirmPruneAll, titleVisibility: .visible) {
            Button("Prune all images", role: .destructive) {
                Task { @MainActor in await state.pruneImages(all: true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes ALL images, including ones currently in use. The buildkit builder cache is not affected.")
        }
        .confirmationDialog("Delete buildkit builder?", isPresented: $confirmBuilder, titleVisibility: .visible) {
            Button("Delete buildkit builder", role: .destructive) {
                Task { @MainActor in await state.deleteBuildkitBuilder() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The buildkit builder holds the build cache. It is recreated on the next build.")
        }
        .confirmationDialog("Full cleanup?", isPresented: $confirmFull, titleVisibility: .visible) {
            Button("Full cleanup", role: .destructive) {
                Task { @MainActor in await state.fullCleanup() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Deletes the buildkit builder and prunes ALL images.")
        }
    }

    private func cleanupButton(_ title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(role: destructive ? .destructive : nil, action: action) {
            Text(title)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .disabled(state.isCleaning)
    }

    private func storageRow(_ title: String, _ bytes: UInt64?) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(bytes.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) } ?? "—")
                .monospacedDigit()
        }
        .font(.callout)
    }

    private var recentContainers: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Containers")
                .font(.headline)
            if state.containers.isEmpty {
                EmptyStateView(
                    systemImage: "shippingbox",
                    title: "No containers",
                    message: "Run a container from the Containers page, or use `docker run` from the CLI."
                )
                .frame(height: 200)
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
                .font(.system(size: 28, weight: .semibold, design: .rounded))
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
