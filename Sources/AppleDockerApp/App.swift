//===----------------------------------------------------------------------===//
// AppleDockerApp — SwiftUI application entry point (GUI mode).
//===----------------------------------------------------------------------===//

import SwiftUI
import AppKit
import ServiceManagement
import ContainerBackend

/// The main-window sidebar sections. Top-level so AppState can tag running
/// operations with the section that owns them.
enum SidebarItem: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard"
    case containers = "Containers"
    case images = "Images"
    case builds = "Builds"
    case volumes = "Volumes"
    case networks = "Networks"
    case compose = "Compose"
    case editor = "Editor"
    case activity = "Activity Monitor"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .dashboard: "gauge"
        case .containers: "shippingbox"
        case .images: "photo.on.rectangle"
        case .builds: "hammer"
        case .volumes: "externaldrive"
        case .networks: "network"
        case .compose: "square.stack.3d.up"
        case .editor: "doc.plaintext"
        case .activity: "waveform.path.ecg"
        }
    }

    /// Items shown in the navigation rail. Editor is opened from Compose.
    static var railItems: [SidebarItem] {
        [.dashboard, .containers, .images, .volumes, .networks, .compose, .builds, .activity]
    }
}

public struct AppleDockerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState()
    @AppStorage("showMenuBar") private var showMenuBar = true
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("pollInterval") private var pollInterval = 4.0

    public init() {}

    private func confirmRuntimeInstall() {
        let installed = state.runtimeInstalled
        let title = installed == nil
            ? "Install container \(RuntimeVersion.recommended)?"
            : "Upgrade container to \(RuntimeVersion.recommended)?"
        guard confirm(
            title: title,
            message: "Downloads Apple's signed installer, verifies its SHA-256 checksum, and installs it. You will be asked for your administrator password.",
            action: installed == nil ? "Install" : "Upgrade"
        ) else { return }
        Task { @MainActor in await state.upgradeRuntime() }
    }

    private func confirmCLIInstall() {
        guard confirm(
            title: "Install CLI?",
            message: "Installs macker to /usr/local/bin and links it as docker and docker-compose. You will be asked for your administrator password.",
            action: "Install CLI"
        ) else { return }
        Task { @MainActor in await state.installCLI() }
    }

    private func confirmAppInstall() {
        guard confirm(
            title: "Install app in Applications?",
            message: "Copies Macker into /Applications so it can be launched from Launchpad or Spotlight. You will be asked for your administrator password.",
            action: "Install app"
        ) else { return }
        Task { @MainActor in await state.installApp() }
    }

    private func confirm(title: String, message: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: action)
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    public var body: some Scene {
        Window("Macker", id: "main") {
            RootView()
                .environment(state)
                .appThemed()
                .frame(minWidth: 1120, minHeight: 740)
                .task { state.startPolling() }
                .onDisappear { state.stopPolling() }
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Macker") {
                    NSApp.orderFrontStandardAboutPanel(nil)
                }
            }
            CommandMenu("Runtime") {
                Button("Refresh") {
                    Task { @MainActor in await state.refresh() }
                }
                Menu("Refresh interval") {
                    ForEach([2.0, 4.0, 8.0, 15.0], id: \.self) { interval in
                        Button {
                            pollInterval = interval
                        } label: {
                            if pollInterval == interval {
                                Label("\(Int(interval)) seconds", systemImage: "checkmark")
                            } else {
                                Text("\(Int(interval)) seconds")
                            }
                        }
                    }
                }
                Button("Install container runtime") {
                    confirmRuntimeInstall()
                }
                .disabled(state.isUpgradingRuntime)
                Divider()
                Button("Install CLI") {
                    confirmCLIInstall()
                }
                .disabled(state.isInstalling)
                Button("Install app in Applications") {
                    confirmAppInstall()
                }
                .disabled(state.isInstallingApp)
                Divider()
                Toggle("Show menu bar extra", isOn: $showMenuBar)
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        do {
                            if newValue {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = !newValue
                        }
                    }
            }
        }

        MenuBarExtra("Macker", systemImage: "shippingbox", isInserted: $showMenuBar) {
            MenuBarView()
                .environment(state)
                .appThemed()
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let symbol = NSImage(systemSymbolName: "shippingbox", accessibilityDescription: "Macker") {
            let config = NSImage.SymbolConfiguration(pointSize: 128, weight: .regular)
            if let large = symbol.withSymbolConfiguration(config) {
                NSApp.applicationIconImage = large
            } else {
                NSApp.applicationIconImage = symbol
            }
        }
    }
}

/// Custom shell: a dark navigation rail and a full-bleed content canvas.
private struct RootView: View {
    @Environment(AppState.self) private var state
    @State private var selection: SidebarItem = .dashboard

    var body: some View {
        HStack(spacing: 0) {
            NavRail(selection: $selection)
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .pageCanvas()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                operationsIndicator
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .dashboard:
            DashboardView()
        case .containers:
            ContainerListView()
        case .images:
            ImageListView()
        case .builds:
            BuildsView()
        case .volumes:
            VolumeListView()
        case .networks:
            NetworkListView()
        case .compose:
            ComposeView()
        case .editor:
            ComposeEditorView()
        case .activity:
            ActivityMonitorView()
        }
    }

    private var operationsIndicator: some View {
        let count = state.operations.count
        return Menu {
            if count == 0 {
                Text("No operations running")
                    .font(.callout)
            } else {
                ForEach(state.operations) { op in
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(op.title)
                            if let section = op.section {
                                Text(section.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                if count > 0 {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "terminal")
                }
                if count > 0 {
                    Text("\(count)")
                        .font(.caption.bold())
                }
            }
            .padding(.horizontal, 4)
        }
        .help(count > 0 ? "\(count) operation(s) running" : "No operations running")
    }
}

/// Dark navigation rail used instead of the system sidebar list.
private struct NavRail: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selection: SidebarItem
    @AppStorage("appTheme") private var appTheme = AppTheme.system

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(SidebarItem.railItems) { item in
                        railButton(item)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
            }
            Spacer(minLength: 12)
            footer
        }
        .frame(width: 228)
        .background(MackerTheme.rail(colorScheme))
    }

    private var brand: some View {
        HStack(spacing: 10) {
            Image(systemName: "shippingbox.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text("Macker")
                    .font(.headline)
                    .foregroundStyle(MackerTheme.railText(colorScheme))
                Text("Native containers")
                    .font(.caption)
                    .foregroundStyle(MackerTheme.railMuted(colorScheme))
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private func railButton(_ item: SidebarItem) -> some View {
        let selected = selection == item
        return Button {
            selection = item
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 18)
                Text(item.rawValue)
                    .font(.callout.weight(selected ? .semibold : .medium))
                Spacer()
                if let count = badge(for: item) {
                    Text("\(count)")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(selected ? 0.22 : 0.10), in: Capsule())
                }
                if state.hasActiveOperation(in: item) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                }
            }
            .foregroundStyle(selected ? Color.white : MackerTheme.railText(colorScheme).opacity(0.86))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                selected ? MackerTheme.accent : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private func badge(for item: SidebarItem) -> Int? {
        switch item {
        case .containers: state.containers.count
        case .images: state.images.count
        case .volumes: state.volumes.count
        case .networks: state.networks.count
        default: nil
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            RuntimeStatusPill(isRunning: state.isDaemonRunning)
            HStack(spacing: 6) {
                ForEach(AppTheme.allCases) { theme in
                    Button {
                        appTheme = theme
                    } label: {
                        Text(theme.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(appTheme == theme ? Color.white : MackerTheme.railMuted(colorScheme))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                appTheme == theme ? Color.white.opacity(0.16) : Color.clear,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
    }
}
