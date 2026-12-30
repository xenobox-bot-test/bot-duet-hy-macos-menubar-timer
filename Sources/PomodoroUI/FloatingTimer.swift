import AppKit
import PomodoroCore
import SwiftUI

@MainActor
public final class FloatingTimer {
    private static let margin: CGFloat = 20

    private let makeContent: () -> (view: NSView, size: CGSize)
    private let frameName: String
    private(set) var panel: NSPanel?

    public init(_ content: some View, frameName: String = "FloatingTimer") {
        makeContent = {
            let view = ClickThroughHostingView(rootView: content)
            let size = view.fittingSize
            view.sizingOptions = []
            return (view, size)
        }
        self.frameName = frameName
    }

    public func setVisible(_ isVisible: Bool) {
        guard isVisible else {
            panel?.orderOut(nil)
            return
        }
        let panel = panel ?? makePanel()
        self.panel = panel
        let areas = NSScreen.screens.map { $0.frame.insetBy(dx: Self.margin, dy: Self.margin) }
        if !areas.contains(where: { $0.intersects(panel.frame) }) { moveToCorner(panel) }
        panel.orderFrontRegardless()
    }

    public func resize(to size: CGSize) {
        guard let panel, let area = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        panel.setFrame(Self.frame(panel.frame, resizedTo: size, in: area), display: true)
    }

    static func frame(_ frame: CGRect, resizedTo size: CGSize, in area: CGRect) -> CGRect {
        let x = frame.midX > area.midX ? frame.maxX - size.width : frame.minX
        let y = frame.midY > area.midY ? frame.maxY - size.height : frame.minY
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    private func makePanel() -> NSPanel {
        let (content, size) = makeContent()
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.contentView = content
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        if !panel.setFrameUsingName(frameName) { moveToCorner(panel) }
        panel.setContentSize(size)
        panel.setFrameAutosaveName(frameName)
        return panel
    }

    private func moveToCorner(_ panel: NSPanel) {
        guard let area = NSScreen.main?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: area.maxX - panel.frame.width - Self.margin, y: area.minY + Self.margin))
    }
}

struct WindowDragArea: NSViewRepresentable {
    var actions: @MainActor () -> [MenuAction] = { [] }
    var addTasks: @MainActor ([TaskLines.Line]) -> Void = { _ in }
    var isTarget: @MainActor (Bool) -> Void = { _ in }

    func makeNSView(context: Context) -> DragView {
        let view = DragView()
        view.registerForDraggedTypes(DroppedTasks.types)
        return view
    }

    func updateNSView(_ view: DragView, context: Context) {
        view.actions = actions
        view.addTasks = addTasks
        view.isTarget = isTarget
    }

    final class DragView: NSView {
        var actions: @MainActor () -> [MenuAction] = { [] }
        var addTasks: @MainActor ([TaskLines.Line]) -> Void = { _ in }
        var isTarget: @MainActor (Bool) -> Void = { _ in }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            guard
                sender.draggingSourceOperationMask.contains(.copy),
                !DroppedTasks.tasks(on: sender.draggingPasteboard).isEmpty
            else { return [] }
            isTarget(true)
            return .copy
        }

        override func draggingExited(_ sender: NSDraggingInfo?) {
            isTarget(false)
        }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            isTarget(false)
            let tasks = DroppedTasks.tasks(on: sender.draggingPasteboard)
            guard !tasks.isEmpty else { return false }
            addTasks(tasks)
            return true
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            let choices = actions()
            return choices.isEmpty ? nil : ActionMenu(choices)
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
