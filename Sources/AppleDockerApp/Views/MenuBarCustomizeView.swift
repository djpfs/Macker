//===----------------------------------------------------------------------===//
// MenuBarCustomizeView — menu bar visibility, metrics, and ordering.
//===----------------------------------------------------------------------===//

import SwiftUI

/// Sheet used from the menu bar extra to customize what the extra shows.
struct MenuBarCustomizeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("showMenuBar") private var showMenuBar = true
    @AppStorage("menuBarConfig") private var menuBarConfig = MenuBarConfig()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Customize menu bar")
                    .font(.title2.weight(.semibold))
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }

            Toggle("Show menu bar extra", isOn: $showMenuBar)

            HStack {
                Text("Max containers in list")
                Spacer()
                Stepper("\(menuBarConfig.maxContainers)", value: $menuBarConfig.maxContainers, in: 0...20)
            }

            MenuBarItemsPicker(config: $menuBarConfig)

            Text("Move items between the columns to enable or hide them. Use the arrows or drag to reorder the active items.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 560, height: 520)
    }
}

/// A two-column picker for the menu bar items: available on the left, active
/// on the right. Items move with the chevron buttons or by dragging.
struct MenuBarItemsPicker: View {
    @Binding var config: MenuBarConfig
    @State private var availableSelection: MenuBarItem?
    @State private var activeSelection: MenuBarItem?

    private var available: [MenuBarItem] {
        MenuBarItem.allCases.filter { !config.activeItems.contains($0) }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Available")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                List(available, selection: $availableSelection) { item in
                    Label(item.label, systemImage: item.systemImage)
                        .tag(item)
                        .draggable(item)
                }
                .listStyle(.bordered)
                .frame(minHeight: 220)
                .dropDestination(for: MenuBarItem.self) { items, _ in
                    for item in items {
                        config.activeItems.removeAll { $0 == item }
                    }
                    return true
                }
            }

            VStack(spacing: 8) {
                Button {
                    if let item = availableSelection {
                        config.activeItems.append(item)
                        availableSelection = nil
                    }
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(availableSelection == nil)
                .help("Add selected item")

                Button {
                    if let item = activeSelection {
                        config.activeItems.removeAll { $0 == item }
                        activeSelection = nil
                    }
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(activeSelection == nil)
                .help("Remove selected item")

                Divider().frame(width: 20)

                Button {
                    moveActive(-1)
                } label: {
                    Image(systemName: "chevron.up")
                }
                .disabled(!canMoveActive(-1))
                .help("Move up")

                Button {
                    moveActive(1)
                } label: {
                    Image(systemName: "chevron.down")
                }
                .disabled(!canMoveActive(1))
                .help("Move down")
            }
            .buttonStyle(.bordered)
            .padding(.top, 18)

            VStack(alignment: .leading, spacing: 4) {
                Text("Active")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                List(config.activeItems, selection: $activeSelection) { item in
                    Label(item.label, systemImage: item.systemImage)
                        .tag(item)
                        .draggable(item)
                }
                .listStyle(.bordered)
                .frame(minHeight: 220)
                .dropDestination(for: MenuBarItem.self) { items, _ in
                    for item in items {
                        config.activeItems.removeAll { $0 == item }
                        config.activeItems.append(item)
                    }
                    return true
                }
            }
        }
    }

    private func canMoveActive(_ offset: Int) -> Bool {
        guard let sel = activeSelection,
              let idx = config.activeItems.firstIndex(of: sel) else { return false }
        let newIdx = idx + offset
        return newIdx >= 0 && newIdx < config.activeItems.count
    }

    private func moveActive(_ offset: Int) {
        guard let sel = activeSelection,
              let idx = config.activeItems.firstIndex(of: sel) else { return }
        let newIdx = idx + offset
        guard newIdx >= 0 && newIdx < config.activeItems.count else { return }
        config.activeItems.remove(at: idx)
        config.activeItems.insert(sel, at: newIdx)
    }
}
