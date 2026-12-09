import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: DownloadStore
    @ObservedObject private var updater = AppUpdater.shared
    @Namespace private var glassSpace
    @State private var dropTargeted = false
    @State private var typeMenuOpen = false
    @State private var railDismissing = false
    @State private var dismissTargetCategory: FileKind.Category?
    @State private var fluidMenuOpen = false
    @State private var fluidDismissing = false
    @State private var fluidDismissTarget: SidebarFilter?

    var body: some View {
        ZStack {
            WindowWallpaperGlass()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                toolbar
                GeometryReader { geo in
                    let compact = geo.size.width < Theme.splitLayoutMinWidth
                    GlassEffectContainer(spacing: 0) {
                        HStack(alignment: .top, spacing: Theme.spaceMD) {
                            if compact {
                                compactPanes
                            } else {
                                splitPanes
                            }
                        }
                        .padding(.horizontal, Theme.spaceMD)
                        .padding(.bottom, Theme.spaceMD)
                    }
                    .onAppear { store.compactLayout = compact }
                    .onChange(of: compact) { _, value in
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                            store.compactLayout = value
                            if !value {
                                store.compactInspectorShown = false
                                typeMenuOpen = false
                                fluidMenuOpen = false
                            }
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .background(.clear)
        .containerBackground(.clear, for: .window)
        .onExitCommand {
            if fluidMenuOpen {
                fluidMenuOpen = false
            } else if typeMenuOpen {
                typeMenuOpen = false
            } else if store.selectionState.isMultiple {
                store.collapseSelection()
            }
        }
        .sheet(isPresented: $store.showingAdd) {
            AddDownloadSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $store.showingSettings) {
            SettingsView()
                .environmentObject(store)
        }
        .sheet(isPresented: $updater.showUpdateSheet) {
            UpdateView(updater: updater)
        }
        .alert("You're Up to Date", isPresented: $updater.showUpToDateAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("GDM \(updater.currentVersion) is currently the newest version available.")
        }
        .alert("Update Check Failed", isPresented: Binding(
            get: { updater.errorMessage != nil && !updater.showUpdateSheet },
            set: { if !$0 { updater.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { updater.errorMessage = nil }
        } message: {
            Text(updater.errorMessage ?? "")
        }
        .alert("Engine", isPresented: Binding(
            get: { store.engineError != nil },
            set: { if !$0 { store.engineError = nil } }
        )) {
            Button("OK", role: .cancel) { store.engineError = nil }
        } message: {
            Text(store.engineError ?? "")
        }
        .onReceive(NotificationCenter.default.publisher(for: .gopeedNewDownload)) { _ in
            store.showingAdd = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .gdmDropTargeted)) { note in
            dropTargeted = note.object as? Bool ?? false
        }
        .onReceive(NotificationCenter.default.publisher(for: .gdmDroppedLinks)) { note in
            guard let links = note.object as? [String] else { return }
            Task { await store.addLinks(links) }
        }
        .overlayPreferenceValue(TypeMenuAnchorKey.self) { anchor in
            GeometryReader { proxy in
                if typeMenuOpen, store.compactLayout, let anchor {
                    let frame = proxy[anchor]
                    let halfRail = TypeRailMetrics.height / 2
                    // Open: top of rail aligns with top of button (rail covers button and extends downward)
                    let topY = max(8, frame.minY)
                    let centerYOpen = topY + halfRail
                    // Dismiss target: slide rail until selected item centers on button
                    let targetCategory = dismissTargetCategory ?? store.typeFilter
                    let centerYSel = typeRailCenterY(buttonMidY: frame.midY, for: targetCategory)
                    let centerY = railDismissing ? centerYSel : centerYOpen
                    ZStack {
                        Color.black.opacity(0.001)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                                    typeMenuOpen = false
                                }
                            }
                        TypeFilterRail(selection: $store.typeFilter) { category in
                            dismissRail(target: category)
                        }
                        .position(x: frame.midX, y: centerY)
                        .opacity(railDismissing ? 0 : 1)
                        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: railDismissing)
                        .allowsHitTesting(!railDismissing)
                        .transition(.scale(scale: 0.88, anchor: .top).combined(with: .opacity))
                        .onChange(of: store.typeFilter) { _, newCategory in
                            dismissRail(target: newCategory)
                        }
                    }
                }
            }
        }
        .overlayPreferenceValue(FluidMenuAnchorKey.self) { anchor in
            GeometryReader { proxy in
                if fluidMenuOpen, store.compactLayout, let anchor {
                    let frame = proxy[anchor]
                    let halfRail = FluidRailMetrics.height / 2
                    // Open: top of rail aligns with top of button (rail covers button and extends downward)
                    let topY = max(8, frame.minY)
                    let centerYOpen = topY + halfRail
                    // Dismiss target: slide rail until selected item centers on button
                    let targetFilter = fluidDismissTarget ?? store.filter
                    let centerYSel = fluidRailCenterY(buttonMidY: frame.midY, for: targetFilter)
                    let centerY = fluidDismissing ? centerYSel : centerYOpen
                    ZStack {
                        Color.black.opacity(0.001)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                                    fluidMenuOpen = false
                                }
                            }
                        FluidFilterRail(selection: $store.filter) { filter in
                            dismissFluidRail(target: filter)
                        }
                        .position(x: frame.midX, y: centerY)
                        .opacity(fluidDismissing ? 0 : 1)
                        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: fluidDismissing)
                        .allowsHitTesting(!fluidDismissing)
                        .transition(.scale(scale: 0.88, anchor: .top).combined(with: .opacity))
                        .onChange(of: store.filter) { _, newFilter in
                            dismissFluidRail(target: newFilter)
                        }
                    }
                }
            }
        }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: Theme.paneRadius, style: .continuous)
                    .fill(Color.black.opacity(0.28))
                    .overlay {
                        VStack(spacing: 10) {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 28, weight: .semibold))
                            Text("Drop links to download")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                    }
                    .padding(Theme.spaceLG)
                    .allowsHitTesting(false)
            }
        }
    }

    private var listPane: some View {
        DownloadListPane()
            .frame(maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Theme.paneRadius, style: .continuous))
            .paneGlass(opacity: store.panelOpacity)
            .glassEffectUnion(id: "list", namespace: glassSpace)
    }

    private var inspectorPane: some View {
        InspectorPane()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Theme.paneRadius, style: .continuous))
            .paneGlass(opacity: store.panelOpacity)
            .glassEffectUnion(id: "inspector", namespace: glassSpace)
            .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    private func showInspectorButton(_ action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.86), action)
        } label: {
            Image(systemName: "sidebar.right")
                .resizable()
                .scaledToFit()
                .frame(width: Theme.iconSize, height: Theme.iconSize)
                .foregroundStyle(Theme.secondary)
                .frame(width: 44, height: 120)
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(FullAreaButtonStyle())
        .liquidGlass(cornerRadius: 18)
        .glassEffectUnion(id: "inspectorToggle", namespace: glassSpace)
        .help("Show Inspector")
    }

    /// Wide windows: list and inspector side by side.
    @ViewBuilder
    private var splitPanes: some View {
        listPane
            .frame(minWidth: Theme.listPaneMinWidth)
            .frame(maxWidth: store.inspectorCollapsed ? .infinity : 520)
        if store.inspectorCollapsed {
            showInspectorButton { store.inspectorCollapsed = false }
        } else {
            inspectorPane
                .frame(minWidth: Theme.inspectorMinWidth)
        }
    }

    /// Narrow windows: one pane at a time instead of squeezing both.
    @ViewBuilder
    private var compactPanes: some View {
        if store.compactInspectorShown {
            inspectorPane
        } else {
            listPane
                .frame(maxWidth: .infinity)
            showInspectorButton { store.compactInspectorShown = true }
        }
    }

    private func dismissRail(target category: FileKind.Category) {
        guard !railDismissing else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            dismissTargetCategory = category
            railDismissing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                typeMenuOpen = false
            }
            railDismissing = false
            dismissTargetCategory = nil
        }
    }

    /// Keeps the selected row on the toolbar button. The capsule slides up or down around it.
    private func typeRailCenterY(buttonMidY: CGFloat, for category: FileKind.Category) -> CGFloat {
        let index = FileKind.Category.allCases.firstIndex(of: category) ?? 0
        let selectedY = TypeRailMetrics.selectedCenterY(index: index)
        return buttonMidY - selectedY + TypeRailMetrics.height / 2
    }

    private func dismissFluidRail(target filter: SidebarFilter) {
        guard !fluidDismissing else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            fluidDismissTarget = filter
            fluidDismissing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                fluidMenuOpen = false
            }
            fluidDismissing = false
            fluidDismissTarget = nil
        }
    }

    /// Keeps the selected row on the toolbar button. The capsule slides up or down around it.
    private func fluidRailCenterY(buttonMidY: CGFloat, for filter: SidebarFilter) -> CGFloat {
        let index = SidebarFilter.allCases.firstIndex(of: filter) ?? 0
        let selectedY = FluidRailMetrics.selectedCenterY(index: index)
        return buttonMidY - selectedY + FluidRailMetrics.height / 2
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: 68, height: 12)

            if store.compactLayout {
                FluidTabBar(selection: $store.filter, compact: true, menuOpen: $fluidMenuOpen)
                    .onChange(of: fluidMenuOpen) { _, isOpen in
                        if isOpen && typeMenuOpen {
                            typeMenuOpen = false
                        }
                    }
                TypeTabBar(selection: $store.typeFilter, compact: true, menuOpen: $typeMenuOpen)
                    .onChange(of: typeMenuOpen) { _, isOpen in
                        if isOpen && fluidMenuOpen {
                            fluidMenuOpen = false
                        }
                    }
                SearchBar(text: $store.search)
                    .id("gdm.search")
                sortMenu
                Spacer(minLength: 0)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FluidTabBar(selection: $store.filter, compact: false)
                        TypeTabBar(selection: $store.typeFilter, compact: false)
                    }
                }

                SearchBar(text: $store.search)
                    .id("gdm.search")

                sortMenu
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Theme.toolbarHeight)
        .padding(.top, 8)
        .padding(.trailing, 16)
        .padding(.bottom, 14)
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: store.compactLayout)
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sort By", selection: $store.sort) {
                ForEach(TaskSort.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            Button(store.sortAscending ? "Sort Descending" : "Sort Ascending") {
                store.sortAscending.toggle()
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .resizable()
                .scaledToFit()
                .frame(width: Theme.iconSize, height: Theme.iconSize)
                .foregroundStyle(Theme.secondary)
                .frame(width: Theme.toolbarHeight, height: Theme.toolbarHeight)
                .contentShape(Circle())
        }
        .buttonStyle(FullAreaButtonStyle())
        .menuIndicator(.hidden)
        .sizedGlass(width: Theme.toolbarHeight, height: Theme.toolbarHeight, cornerRadius: Theme.toolbarHeight / 2)
        .help("Sort downloads")
        .focusable(false)
    }
}

private struct SearchBar: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .resizable()
                .scaledToFit()
                .frame(width: Theme.iconSize, height: Theme.iconSize)
                .foregroundStyle(Theme.tertiary)
            TextField("Search downloads...", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .foregroundStyle(.white)
                .background(.clear)
                .focused($focused)
        }
        .padding(.horizontal, 22)
        .frame(minWidth: 160, idealWidth: 200, maxWidth: 240)
        .layoutPriority(1)
        .sizedGlass(height: Theme.toolbarHeight, cornerRadius: Theme.toolbarHeight / 2)
    }
}
