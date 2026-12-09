import SwiftUI

struct DownloadListPane: View {
    @EnvironmentObject private var store: DownloadStore

    var body: some View {
        GeometryReader { geo in
            let useGrid = geo.size.width >= Theme.listGridBreakpoint
            let columns = gridColumns(for: geo.size.width, count: store.visibleTasks.count)
            VStack(spacing: 0) {
                HStack(spacing: Theme.spaceSM) {
                    Label("Downloads", systemImage: "arrow.down")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolRenderingMode(.hierarchical)
                    Spacer()
                    if store.selectionState.isMultiple {
                        Text("\(store.selectionState.count) selected")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(store.visibleTasks.count) Total")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondary)
                    }
                    if store.visibleTasks.count > 1 {
                        Button(store.allVisibleSelected ? "Deselect" : "Select All") {
                            store.toggleSelectAllVisible()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                        .help(store.allVisibleSelected ? "Keep only the current download selected" : "Select every visible download")
                        .focusable(false)
                    }
                }
                .padding(.horizontal, Theme.spaceLG)
                .padding(.top, Theme.spaceMD)
                .padding(.bottom, Theme.spaceLG)

                ScrollView {
                    Group {
                        if useGrid {
                            LazyVGrid(columns: columns, spacing: Theme.spaceSM) {
                                cards(layout: .grid)
                            }
                        } else {
                            LazyVStack(spacing: Theme.spaceSM) {
                                cards(layout: .list)
                            }
                        }
                    }
                    .padding(.horizontal, Theme.spaceMD)
                    .padding(.top, Theme.spaceSM)
                    .padding(.bottom, Theme.spaceSM)
                }
                .scrollIndicators(.never)
                .scrollClipFade()

                if store.selectionState.isMultiple {
                    selectionActions
                        .padding(.horizontal, Theme.spaceLG)
                        .padding(.top, Theme.spaceSM)
                }

                HStack(spacing: 12) {
                    Button {
                        store.showingAdd = true
                    } label: {
                        Label("Add Download...", systemImage: "plus")
                    }
                    .buttonStyle(CapsuleActionButtonStyle())
                    .focusable(false)
                    Button {
                        Task { await store.pasteFromClipboard() }
                    } label: {
                        Image(systemName: "doc.on.clipboard")
                            .resizable()
                            .scaledToFit()
                            .frame(width: Theme.iconSize, height: Theme.iconSize)
                    }
                    .buttonStyle(CapsuleActionButtonStyle(kind: .icon))
                    .help("Paste link from clipboard")
                    .focusable(false)
                    Spacer()
                    Button {
                        store.showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .resizable()
                            .scaledToFit()
                            .frame(width: Theme.settingsIconSize, height: Theme.settingsIconSize)
                    }
                    .buttonStyle(CapsuleActionButtonStyle(kind: .icon))
                    .help("Settings")
                    .focusable(false)
                }
                .padding(.horizontal, Theme.spaceLG)
                .padding(.vertical, Theme.spaceLG)
            }
        }
        .onAppear {
            if store.selection == nil, let first = store.visibleTasks.first {
                store.selectOnly(first.id)
            }
        }
    }

    private var selectionActions: some View {
        HStack(spacing: 8) {
            selectionAction("pause.fill", help: "Pause selected", enabled: store.canPauseSelected) {
                Task { await store.pauseSelected() }
            }
            selectionAction("play.fill", help: "Resume selected", enabled: store.canResumeSelected) {
                Task { await store.resumeSelected() }
            }
            selectionAction("folder", help: "Reveal selected in Finder", enabled: true) {
                store.revealSelected()
            }
            selectionAction("minus", help: "Remove selected from list", enabled: true) {
                Task { await store.deleteSelected(removeFiles: false) }
            }
            selectionAction("trash", help: "Delete selected files", enabled: true, danger: true) {
                Task { await store.deleteSelected(removeFiles: true) }
            }
            Spacer(minLength: 0)
        }
    }

    private func selectionAction(_ symbol: String, help: String, enabled: Bool, danger: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .frame(width: Theme.iconSize, height: Theme.iconSize)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(danger ? Theme.danger.opacity(0.88) : Theme.toolbarFill, in: Circle())
                .overlay {
                    Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                }
                .contentShape(Circle())
                .opacity(enabled ? 1 : 0.38)
        }
        .buttonStyle(FullAreaButtonStyle())
        .disabled(!enabled)
        .help(help)
        .focusable(false)
    }

    private func gridColumns(for width: CGFloat, count: Int) -> [GridItem] {
        let minTile: CGFloat = 260
        let spacing = Theme.spaceSM
        let inner = max(minTile, width - Theme.spaceMD * 2)
        let maxCols = max(1, Int((inner + spacing) / (minTile + spacing)))
        let cols = min(maxCols, max(1, count))
        return Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: cols)
    }

    @ViewBuilder
    private func cards(layout: DownloadCard.Layout) -> some View {
        ForEach(store.visibleTasks) { task in
            DownloadCard(
                task: task,
                selected: store.selectionState.contains(task.id),
                layout: layout,
                actionsOpen: store.openCardActions == task.id,
                onSelect: {
                    store.handleCardSelect(task.id)
                },
                onSetActionsOpen: { open in
                    if open {
                        store.openCardActions = task.id
                    } else if store.openCardActions == task.id {
                        store.openCardActions = nil
                    }
                },
                onPause: { Task { await store.pause(task) } },
                onResume: { Task { await store.resume(task) } },
                onOpen: { store.openFile(task) },
                onReveal: { store.reveal(task) },
                onRemove: { Task { await store.delete(task, removeFiles: false) } },
                onDelete: { Task { await store.delete(task, removeFiles: true) } },
                dragFileURL: task.status == .done ? task.fileURL.flatMap { url in
                    FileManager.default.fileExists(atPath: url.path) ? url : nil
                } : nil,
                onFileMoved: { store.noteFileMoved(id: task.id, to: $0) }
            )
            .equatable()
            .focusable(false)
            .contextMenu { cardContextMenu(task) }
        }
    }

    @ViewBuilder
    private func cardContextMenu(_ task: DownloadTask) -> some View {
        let targets = store.actionTargets(for: task)
        let plural = targets.count > 1
        if targets.contains(where: \.canPause) {
            Button(plural ? "Pause Selected" : "Pause") {
                Task { await store.pause(tasks: targets) }
            }
        }
        if targets.contains(where: \.canResume) {
            Button(plural ? "Resume Selected" : "Resume") {
                Task { await store.resume(tasks: targets) }
            }
        }
        if targets.contains(where: { $0.status == .done }) {
            Button(plural ? "Open Selected" : "Open") {
                for task in targets where task.status == .done {
                    store.openFile(task)
                }
            }
        }
        Button(plural ? "Reveal Selected in Finder" : "Reveal in Finder") {
            store.reveal(tasks: targets)
        }
        Divider()
        Button(plural ? "Remove Selected from List" : "Remove from List") {
            Task { await store.delete(tasks: targets, removeFiles: false) }
        }
        Button(plural ? "Delete Selected Files" : "Delete File", role: .destructive) {
            Task { await store.delete(tasks: targets, removeFiles: true) }
        }
        Divider()
        Button("Select All") {
            store.selectAllVisible()
        }
        .disabled(store.visibleTasks.isEmpty)
        if store.selectionState.isMultiple {
            Button("Deselect") {
                store.collapseSelection()
            }
        }
    }
}
