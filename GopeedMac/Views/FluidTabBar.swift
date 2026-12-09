import SwiftUI

struct FluidMenuAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

/// 60pt fully rounded sliding-pill tabs. Labels fill the capsule so the whole tab is clickable.
struct FluidTabBar: View {
    @Binding var selection: SidebarFilter
    var compact: Bool = false
    @Binding var menuOpen: Bool
    @Namespace private var tabNamespace

    init(selection: Binding<SidebarFilter>, compact: Bool = false, menuOpen: Binding<Bool> = .constant(false)) {
        _selection = selection
        self.compact = compact
        _menuOpen = menuOpen
    }

    var body: some View {
        if compact {
            compactBody
        } else {
            expandedBody
        }
    }

    private var expandedBody: some View {
        HStack(spacing: 0) {
            ForEach(SidebarFilter.allCases, id: \.self) { filter in
                let selected = selection == filter
                Button {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                        selection = filter
                    }
                } label: {
                    Text(filter.title)
                        .font(.system(size: 15, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Color.black : Theme.secondary)
                        .frame(width: Theme.tabItemWidth)
                        .frame(maxHeight: .infinity)
                        .background {
                            if selected {
                                Capsule(style: .continuous)
                                    .fill(Color.white)
                                    .padding(4)
                                    .matchedGeometryEffect(id: "fluidTabPill", in: tabNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(FullAreaButtonStyle())
                .focusable(false)
                .focusEffectDisabled()
            }
        }
        .sizedGlass(height: Theme.toolbarHeight, cornerRadius: Theme.toolbarHeight / 2)
    }

    private var compactBody: some View {
        Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                menuOpen.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                if selection != .all {
                    Circle()
                        .fill(selection == .done ? Theme.success : Theme.accent)
                        .frame(width: 7, height: 7)
                }
                Text(selection.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
            }
            .padding(.horizontal, 16)
            .frame(height: Theme.toolbarHeight)
            .contentShape(Capsule())
        }
        .buttonStyle(FullAreaButtonStyle())
        .sizedGlass(height: Theme.toolbarHeight, cornerRadius: Theme.toolbarHeight / 2)
        .opacity(menuOpen ? 0 : 1)
        .anchorPreference(key: FluidMenuAnchorKey.self, value: .bounds) { $0 }
        .help("Filter: \(selection.title)")
        .focusable(false)
    }
}

enum FluidRailMetrics {
    static let rowHeight: CGFloat = 52
    static let railWidth: CGFloat = 114
    static let inset: CGFloat = 6
    static var count: Int { SidebarFilter.allCases.count }
    static var height: CGFloat { inset * 2 + CGFloat(count) * rowHeight }

    static func selectedCenterY(index: Int) -> CGFloat {
        inset + CGFloat(index) * rowHeight + rowHeight / 2
    }
}

/// Vertical rail used by the compact all/active/done filter.
struct FluidFilterRail: View {
    @Binding var selection: SidebarFilter
    var onSelect: ((SidebarFilter) -> Void)? = nil
    @Namespace private var railNamespace

    init(selection: Binding<SidebarFilter>, onSelect: ((SidebarFilter) -> Void)? = nil) {
        _selection = selection
        self.onSelect = onSelect
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(SidebarFilter.allCases) { filter in
                row(filter)
            }
        }
        .padding(.vertical, FluidRailMetrics.inset)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .background(Capsule(style: .continuous).fill(Color.black.opacity(0.62)))
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                }
                .frame(width: FluidRailMetrics.railWidth)
        }
        .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
    }

    private func row(_ filter: SidebarFilter) -> some View {
        let selected = selection == filter
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                selection = filter
            }
            onSelect?(filter)
        } label: {
            HStack(spacing: 8) {
                if filter == .active {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 7, height: 7)
                } else if filter == .done {
                    Circle()
                        .fill(Theme.success)
                        .frame(width: 7, height: 7)
                } else {
                    Circle()
                        .fill(Color.clear)
                        .frame(width: 7, height: 7)
                }
                Text(filter.title)
                    .font(.system(size: 15, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Color.black : Theme.secondary)
            }
            .frame(width: FluidRailMetrics.railWidth - 12, height: FluidRailMetrics.rowHeight)
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(Color.white)
                        .matchedGeometryEffect(id: "fluidRailPill", in: railNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(FullAreaButtonStyle())
        .help("Filter: \(filter.title)")
        .focusable(false)
    }
}
