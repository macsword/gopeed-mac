import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct DownloadCard: View, Equatable {
    enum Layout {
        case list
        case grid
    }

    static func == (lhs: DownloadCard, rhs: DownloadCard) -> Bool {
        lhs.task == rhs.task
            && lhs.selected == rhs.selected
            && lhs.layout == rhs.layout
            && lhs.actionsOpen == rhs.actionsOpen
            && lhs.dragFileURL == rhs.dragFileURL
    }

    static let coordinateSpace = "download-card"
    let task: DownloadTask
    let selected: Bool
    var layout: Layout = .list
    let actionsOpen: Bool
    let onSelect: () -> Void
    let onSetActionsOpen: (Bool) -> Void
    let onPause: () -> Void
    let onResume: () -> Void
    let onOpen: () -> Void
    let onReveal: () -> Void
    let onRemove: () -> Void
    let onDelete: () -> Void
    var dragFileURL: URL?
    var onFileMoved: (URL) -> Void = { _ in }

    @State private var ringHover = false
    @State private var controlFrames: [CGRect] = []

    private let actionsSpring = Animation.spring(response: 0.34, dampingFraction: 0.78)

    private var kind: FileKind { FileKind.kind(for: task.displayName) }

    var body: some View {
        Group {
            if layout == .grid {
                gridContent
            } else {
                listContent
            }
        }
        .padding(.horizontal, Theme.spaceLG)
        .padding(.vertical, layout == .grid ? Theme.spaceMD : Theme.spaceXL)
        .padding(.trailing, 44)
        .frame(
            maxWidth: .infinity,
            minHeight: layout == .grid ? Theme.gridCardHeight : 0,
            maxHeight: layout == .grid ? Theme.gridCardHeight : nil,
            alignment: .topLeading
        )
        .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(selected ? Color.white.opacity(0.38) : Theme.hairline, lineWidth: selected ? 1.5 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .shadow(color: selected ? Color.white.opacity(0.08) : .clear, radius: 12, y: 2)
        .liquidGlass(
            cornerRadius: Theme.cardRadius,
            tint: selected ? Color.black.opacity(0.22) : Color.black.opacity(0.36)
        )
        .overlay {
            if let dragFileURL {
                CompletedFileDragSurface(
                    fileURL: dragFileURL,
                    layout: layout,
                    controlFrames: controlFrames,
                    onClick: selectOrClose,
                    onMoved: onFileMoved
                )
            }
        }
        .overlay(alignment: .trailing) {
            actionCluster
                .padding(.trailing, Theme.spaceMD)
        }
        .coordinateSpace(name: Self.coordinateSpace)
        .onPreferenceChange(CardControlFramesKey.self) { controlFrames = $0 }
        .background {
            OutsideTapCloser(enabled: actionsOpen, onClose: closeActions)
                .allowsHitTesting(false)
        }
        .zIndex(actionsOpen ? 2 : 0)
    }

    private var listContent: some View {
        HStack(spacing: Theme.spaceMD) {
            typeBadge
            metaBlock(lineLimit: 1)
            Spacer(minLength: Theme.spaceSM)
            ringButton
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: selectOrClose)
    }

    private var gridContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            typeBadge
            VStack(spacing: 0) {
                Spacer(minLength: 8)
                HStack {
                    Spacer(minLength: 0)
                    ringButton
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 8)
                metaBlock(lineLimit: 2)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: selectOrClose)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func selectOrClose() {
        if actionsOpen {
            closeActions()
        } else {
            onSelect()
        }
    }

    private func openActions() {
        withAnimation(actionsSpring) {
            onSetActionsOpen(true)
        }
    }

    private func closeActions() {
        withAnimation(actionsSpring) {
            onSetActionsOpen(false)
        }
    }

    private var typeBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(kind.color)
            Image(systemName: kind.symbol)
                .resizable()
                .scaledToFit()
                .frame(width: Theme.iconSize, height: Theme.iconSize)
                .foregroundStyle(.white)
        }
        .frame(width: 52, height: 52)
    }

    private func metaBlock(lineLimit: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.spaceXS) {
            Text(task.displayName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(lineLimit)
                .frame(height: lineLimit == 2 ? 36 : nil, alignment: .topLeading)
            Text(sizeLine)
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
            statusRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statusRow: some View {
        HStack(spacing: Theme.spaceXS) {
            if task.status == .done {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.success)
                Text("Completed")
                    .foregroundStyle(Theme.success)
            } else if task.status == .error {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(task.status.title)
            } else if task.status == .pause {
                Text(ByteFormat.speed(task.speed))
                Text("Paused")
            } else {
                Text(ByteFormat.speed(task.speed))
                if let remaining = task.remaining {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.remaining)
                    Text(ByteFormat.remainingShort(remaining))
                        .foregroundStyle(Theme.remaining)
                }
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(Theme.secondary)
    }

    private var actionCluster: some View {
        ZStack {
            if actionsOpen {
                VStack(spacing: 6) {
                    circleAction("minus", help: "Remove from list", fill: Theme.toolbarFill) {
                        closeActions()
                        onRemove()
                    }
                    circleAction("folder", help: "Reveal in Finder", fill: Theme.toolbarFill) {
                        closeActions()
                        onReveal()
                    }
                    circleAction("trash", help: "Delete file", fill: Theme.danger.opacity(0.88)) {
                        closeActions()
                        onDelete()
                    }
                }
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.46, anchor: .center).combined(with: .opacity),
                    removal: .scale(scale: 0.54, anchor: .center).combined(with: .opacity)
                ))
            } else {
                Button(action: openActions) {
                    Image(systemName: "ellipsis")
                        .resizable()
                        .scaledToFit()
                        .frame(width: Theme.iconSize, height: Theme.iconSize)
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.001), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(FullAreaButtonStyle())
                .cardControlFrame()
                .help("Actions")
                .accessibilityLabel("Actions")
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.7, anchor: .center).combined(with: .opacity),
                    removal: .scale(scale: 0.4, anchor: .center).combined(with: .opacity)
                ))
            }
        }
        .frame(width: 36)
        .fixedSize()
        .allowsHitTesting(true)
        .animation(actionsSpring, value: actionsOpen)
    }

    private func circleAction(_ symbol: String, help: String, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .frame(width: Theme.iconSize, height: Theme.iconSize)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(fill, in: Circle())
                .overlay {
                    Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                }
                .contentShape(Circle())
        }
        .buttonStyle(FullAreaButtonStyle())
        .cardControlFrame()
        .help(help)
    }

    private var ringButton: some View {
        Button {
            if canPause { onPause() }
            else if canResume { onResume() }
            else if canOpen { onOpen() }
        } label: {
            CircularProgressRing(
                progress: task.fraction,
                color: ringColor,
                hovering: ringHover && ringInteractive,
                hoverSymbol: ringHoverSymbol
            )
            .contentShape(Circle())
        }
        .buttonStyle(FullAreaButtonStyle())
        .cardControlFrame()
        .disabled(!ringInteractive)
        .onContinuousHover { phase in
            switch phase {
            case .active: ringHover = true
            case .ended: ringHover = false
            }
        }
        .help(ringHelp)
    }

    private var canPause: Bool { task.canPause }

    private var canResume: Bool { task.canResume }

    private var canOpen: Bool { task.status == .done }

    private var ringInteractive: Bool { canPause || canResume || canOpen }

    private var ringHoverSymbol: String? {
        if canPause { return "pause.fill" }
        if canResume { return "play.fill" }
        if canOpen { return "arrow.up.forward" }
        return nil
    }

    private var ringHelp: String {
        if canPause { return "Pause" }
        if canResume { return "Resume" }
        if canOpen { return "Open" }
        return task.percentText
    }

    private var sizeLine: String {
        if task.totalSize > 0 {
            return "\(ByteFormat.string(task.downloaded)) / \(ByteFormat.string(task.totalSize))  •  \(task.percentText)"
        }
        return "\(ByteFormat.string(task.downloaded))  •  \(task.percentText)"
    }

    private var ringColor: Color {
        if task.status == .done { return Theme.success }
        if task.status == .pause { return Color.white.opacity(0.35) }
        return kind.color
    }
}

private struct CardControlFramesKey: PreferenceKey {
    static var defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}

private extension View {
    func cardControlFrame() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: CardControlFramesKey.self,
                    value: [proxy.frame(in: .named(DownloadCard.coordinateSpace))]
                )
            }
        }
    }
}

/// Drag surface for a finished download. A drop moves the file to the destination.
private struct CompletedFileDragSurface: NSViewRepresentable {
    var fileURL: URL
    var layout: DownloadCard.Layout
    var controlFrames: [CGRect]
    var onClick: () -> Void
    var onMoved: (URL) -> Void

    func makeNSView(context: Context) -> CompletedFileDragView {
        let view = CompletedFileDragView()
        apply(to: view)
        return view
    }

    func updateNSView(_ view: CompletedFileDragView, context: Context) {
        apply(to: view)
    }

    private func apply(to view: CompletedFileDragView) {
        view.fileURL = fileURL
        view.layout = layout
        view.controlFrames = controlFrames
        view.onClick = onClick
        view.onMoved = onMoved
    }
}

private final class CompletedFileDragView: NSView, NSDraggingSource {
    var fileURL: URL?
    var layout: DownloadCard.Layout = .list
    var controlFrames: [CGRect] = []
    var onClick: () -> Void = {}
    var onMoved: (URL) -> Void = { _ in }
    private var downEvent: NSEvent?
    private var downPoint = NSPoint.zero
    private var didDrag = false

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard fileURL != nil, bounds.contains(point) else { return nil }
        if layout == .list, point.x >= bounds.width - 130 { return nil }
        let swiftPoint = CGPoint(x: point.x, y: point.y)
        let cardArea = max(bounds.width * bounds.height, 1)
        let blocked = controlFrames.contains { frame in
            let hole = frame.insetBy(dx: -6, dy: -6)
            guard hole.width > 0, hole.height > 0, hole.width * hole.height < cardArea * 0.7 else { return false }
            return hole.contains(swiftPoint)
        }
        return blocked ? nil : self
    }

    override func mouseDown(with event: NSEvent) {
        downEvent = event
        downPoint = event.locationInWindow
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let downEvent, !didDrag, let fileURL else { return }
        let point = event.locationInWindow
        guard hypot(point.x - downPoint.x, point.y - downPoint.y) >= 4 else { return }
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        didDrag = true
        startDrag(with: downEvent, fileURL: fileURL)
    }

    override func mouseUp(with event: NSEvent) {
        if !didDrag { onClick() }
        downEvent = nil
        didDrag = false
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .move] : []
    }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        session.draggingPasteboard.setString("1", forType: .gdmFileMove)
    }

    private func startDrag(with event: NSEvent, fileURL: URL) {
        let writer = FilePromiseWriter(source: fileURL, onMoved: onMoved)
        let provider = NSFilePromiseProvider(fileType: FileRelocation.promiseType(for: fileURL), delegate: writer)
        provider.userInfo = writer
        let item = NSDraggingItem(pasteboardWriter: provider)
        let icon = NSWorkspace.shared.icon(forFile: fileURL.path)
        let side: CGFloat = 64
        icon.size = NSSize(width: side, height: side)
        let mouse = convert(event.locationInWindow, from: nil)
        item.setDraggingFrame(
            NSRect(x: mouse.x - side / 2, y: mouse.y - side / 2, width: side, height: side),
            contents: icon
        )
        beginDraggingSession(with: [item], event: event, source: self)
    }
}

private final class FilePromiseWriter: NSObject, NSFilePromiseProviderDelegate {
    let source: URL
    let onMoved: (URL) -> Void
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInitiated
        return queue
    }()

    init(source: URL, onMoved: @escaping (URL) -> Void) {
        self.source = source
        self.onMoved = onMoved
    }

    func filePromiseProvider(_ filePromiseProvider: NSFilePromiseProvider, fileNameForType fileType: String) -> String {
        source.lastPathComponent
    }

    func operationQueue(for filePromiseProvider: NSFilePromiseProvider) -> OperationQueue {
        queue
    }

    func filePromiseProvider(_ filePromiseProvider: NSFilePromiseProvider, writePromiseTo url: URL, completionHandler: @escaping (Error?) -> Void) {
        let source = self.source
        queue.addOperation {
            do {
                let moved = try FileRelocation.place(from: source, to: url)
                if moved {
                    DispatchQueue.main.async { self.onMoved(url) }
                }
                completionHandler(nil)
            } catch {
                completionHandler(error)
            }
        }
    }
}

enum FileRelocation {
    /// Moves `source` to `destination`. Returns false when the original file stays put
    /// (same path, or a temporary drop target such as another app's attachment folder).
    static func place(from source: URL, to destination: URL) throws -> Bool {
        let source = source.standardizedFileURL
        let destination = destination.standardizedFileURL
        guard source.path != destination.path else { return false }
        guard FileManager.default.fileExists(atPath: source.path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let parent = destination.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: parent.path) {
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        }
        clearEmptyPlaceholder(at: destination)
        if isTransient(destination) {
            try FileManager.default.copyItem(at: source, to: destination)
            return false
        }
        try FileManager.default.moveItem(at: source, to: destination)
        return true
    }

    static func promiseType(for url: URL) -> String {
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
            return UTType.folder.identifier
        }
        if let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .data) {
            return type.identifier
        }
        return UTType.data.identifier
    }

    static func isTransient(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.path
        let temporary = URL(fileURLWithPath: NSTemporaryDirectory()).standardizedFileURL.path
        let prefix = temporary.hasSuffix("/") ? temporary : temporary + "/"
        if path == temporary || path.hasPrefix(prefix) { return true }
        // Drops into another app land in that app's container or cache, not a folder the user picked.
        if path.contains("/Library/Containers/") || path.contains("/Library/Caches/") { return true }
        return false
    }

    private static func clearEmptyPlaceholder(at url: URL) {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else { return }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? -1
        guard size == 0 else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// Dismisses the card action cluster when the user clicks anywhere outside it.
private struct OutsideTapCloser: NSViewRepresentable {
    var enabled: Bool
    var onClose: () -> Void

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView()
        view.onClose = onClose
        view.setEnabled(enabled)
        return view
    }

    func updateNSView(_ view: MonitorView, context: Context) {
        view.onClose = onClose
        view.setEnabled(enabled)
    }

    final class MonitorView: NSView {
        var onClose: () -> Void = {}
        private var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func setEnabled(_ enabled: Bool) {
            if enabled {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                    guard let self else { return event }
                    let local = self.convert(event.locationInWindow, from: nil)
                    if !self.bounds.contains(local) {
                        DispatchQueue.main.async { self.onClose() }
                    }
                    return event
                }
            } else if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        deinit {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }
}
