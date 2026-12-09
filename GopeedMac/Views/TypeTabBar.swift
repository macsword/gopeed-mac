import SwiftUI

/// 60pt fully rounded type filter. Selected pill uses the file-type color.
struct TypeMenuAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

struct TypeTabBar: View {
    @Binding var selection: FileKind.Category
    var compact: Bool = false
    @Binding var menuOpen: Bool
    @Namespace private var typeNamespace

    init(selection: Binding<FileKind.Category>, compact: Bool = false, menuOpen: Binding<Bool> = .constant(false)) {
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
            ForEach(FileKind.Category.allCases, id: \.self) { category in
                let selected = selection == category
                Button {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                        selection = category
                    }
                } label: {
                    Image(systemName: category.symbol)
                        .resizable()
                        .scaledToFit()
                        .frame(width: Theme.typeTabIconSize, height: Theme.typeTabIconSize)
                        .foregroundStyle(selected
                            ? (category.usesDarkLabel ? Color.black : Color.white)
                            : (category == .all ? Theme.secondary : category.color))
                        .frame(width: Theme.typeTabItemWidth)
                        .frame(maxHeight: .infinity)
                        .background {
                            if selected {
                                Capsule(style: .continuous)
                                    .fill(category.color)
                                    .padding(4)
                                    .matchedGeometryEffect(id: "typeTabPill", in: typeNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(FullAreaButtonStyle())
                .help(category.title)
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
            ZStack {
                if selection != .all {
                    Circle()
                        .fill(selection.color)
                        .padding(4)
                }
                Image(systemName: selection.symbol)
                    .resizable()
                    .scaledToFit()
                    .frame(width: Theme.typeTabIconSize, height: Theme.typeTabIconSize)
                    .foregroundStyle(selection == .all
                        ? Theme.secondary
                        : (selection.usesDarkLabel ? Color.black : Color.white))
            }
            .frame(width: Theme.toolbarHeight, height: Theme.toolbarHeight)
            .contentShape(Circle())
        }
        .buttonStyle(FullAreaButtonStyle())
        .sizedGlass(width: Theme.toolbarHeight, height: Theme.toolbarHeight, cornerRadius: Theme.toolbarHeight / 2)
        .opacity(menuOpen ? 0 : 1)
        .anchorPreference(key: TypeMenuAnchorKey.self, value: .bounds) { $0 }
        .help(selection == .all ? "Filter by file type" : "File Type: \(selection.title)")
        .focusable(false)
    }
}

enum TypeRailMetrics {
    static let rowHeight: CGFloat = 72
    static let railWidth: CGFloat = 72
    static let selectedDiameter: CGFloat = 72
    static let inset: CGFloat = 10
    static var count: Int { FileKind.Category.allCases.count }
    static var height: CGFloat { inset * 2 + CGFloat(count) * rowHeight }

    static func selectedCenterY(index: Int) -> CGFloat {
        inset + CGFloat(index) * rowHeight + rowHeight / 2
    }
}

/// Vertical icon rail used by the compact type filter. The bar is exactly as
/// wide as the selected circle, and that circle stays inside the capsule.
struct TypeFilterRail: View {
    @Binding var selection: FileKind.Category
    var onSelect: ((FileKind.Category) -> Void)? = nil
    @Namespace private var railNamespace

    init(selection: Binding<FileKind.Category>, onSelect: ((FileKind.Category) -> Void)? = nil) {
        _selection = selection
        self.onSelect = onSelect
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(FileKind.Category.allCases) { category in
                row(category)
            }
        }
        .padding(.vertical, TypeRailMetrics.inset)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .background(Capsule(style: .continuous).fill(Color.black.opacity(0.62)))
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                }
                .frame(width: TypeRailMetrics.railWidth)
        }
        .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
    }

    private func row(_ category: FileKind.Category) -> some View {
        let selected = selection == category
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                selection = category
            }
            onSelect?(category)
        } label: {
            ZStack {
                if selected {
                    Circle()
                        .fill(category == .all ? Color.white : category.color)
                        .frame(width: TypeRailMetrics.selectedDiameter, height: TypeRailMetrics.selectedDiameter)
                        .matchedGeometryEffect(id: "railSelectionCircle", in: railNamespace)
                }
                Image(systemName: category.symbol)
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: selected ? 32 : 26,
                        height: selected ? 32 : 26
                    )
                    .foregroundStyle(iconColor(category, selected: selected))
            }
            .frame(width: TypeRailMetrics.selectedDiameter, height: TypeRailMetrics.rowHeight)
            .contentShape(Circle())
        }
        .buttonStyle(FullAreaButtonStyle())
        .help(category.title)
        .focusable(false)
    }

    private func iconColor(_ category: FileKind.Category, selected: Bool) -> Color {
        if selected {
            if category == .all { return .black }
            return category.usesDarkLabel ? .black : .white
        }
        if category == .all { return Theme.secondary }
        return category.color
    }
}
