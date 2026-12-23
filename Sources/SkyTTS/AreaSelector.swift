import AppKit
import Foundation
import SkyTTSCore

/// Full-screen drag-to-select overlays, one per display.
@MainActor
final class AreaSelector {
    private var windows: [SelectionOverlayWindow] = []
    private var completion: ((SelectedRegion?) -> Void)?
    private var activeDisplayID: UInt32?
    private var dragStartGlobal: CGPoint?
    private var currentRectGlobal: CGRect?

    var isSelecting: Bool { completion != nil }

    func begin(completion: @escaping (SelectedRegion?) -> Void) {
        cancel()
        self.completion = completion

        for screen in NSScreen.screens {
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                continue
            }
            let window = SelectionOverlayWindow(screen: screen, displayID: number.uint32Value)
            window.selector = self
            windows.append(window)
            window.orderFrontRegardless()
        }

        NSApp.activate(ignoringOtherApps: true)
        windows.first?.makeKey()
        NSCursor.crosshair.set()
    }

    func cancel() {
        finish(with: nil)
    }

    fileprivate func mouseDown(displayID: UInt32, globalPoint: CGPoint) {
        activeDisplayID = displayID
        dragStartGlobal = globalPoint
        currentRectGlobal = CGRect(origin: globalPoint, size: .zero)
        redraw()
    }

    fileprivate func mouseDragged(globalPoint: CGPoint) {
        guard let start = dragStartGlobal, let displayID = activeDisplayID else { return }
        let raw = rect(from: start, to: globalPoint)
        currentRectGlobal = clamp(raw, toDisplayID: displayID)
        redraw()
    }

    fileprivate func mouseUp(globalPoint: CGPoint) {
        guard let start = dragStartGlobal, let displayID = activeDisplayID else {
            finish(with: nil)
            return
        }
        let raw = rect(from: start, to: globalPoint)
        let clamped = clamp(raw, toDisplayID: displayID)
        let region = SelectedRegion(displayID: displayID, appKitGlobalRect: clamped)
        finish(with: region.isLargeEnough ? region : nil)
    }

    fileprivate func handleEscape() {
        finish(with: nil)
    }

    private func finish(with region: SelectedRegion?) {
        let callback = completion
        completion = nil
        activeDisplayID = nil
        dragStartGlobal = nil
        currentRectGlobal = nil
        for window in windows {
            window.orderOut(nil)
            window.close()
        }
        windows.removeAll()
        NSCursor.arrow.set()
        callback?(region)
    }

    private func redraw() {
        for window in windows {
            window.selectionRectGlobal = currentRectGlobal
            window.contentView?.needsDisplay = true
        }
    }

    private func rect(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }

    private func clamp(_ rect: CGRect, toDisplayID displayID: UInt32) -> CGRect {
        guard let screen = NSScreen.screens.first(where: {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == displayID
        }) else {
            return rect
        }
        return CaptureRegionMath.clamp(rect, to: screen.frame)
    }
}

private final class SelectionOverlayWindow: NSWindow {
    weak var selector: AreaSelector?
    let displayID: UInt32
    var selectionRectGlobal: CGRect?

    init(screen: NSScreen, displayID: UInt32) {
        self.displayID = displayID
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        setFrame(screen.frame, display: true)
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        ignoresMouseEvents = false
        hasShadow = false
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        contentView = SelectionOverlayView(windowRef: self)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

private final class SelectionOverlayView: NSView {
    weak var windowRef: SelectionOverlayWindow?

    init(windowRef: SelectionOverlayWindow) {
        self.windowRef = windowRef
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.28).setFill()
        bounds.fill()

        let help = "Drag to select Skydive’s response area. Esc cancels."
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 16, weight: .medium),
            .foregroundColor: NSColor.white
        ]
        let size = help.size(withAttributes: attributes)
        let point = CGPoint(x: (bounds.width - size.width) / 2, y: bounds.height - 48)
        help.draw(at: point, withAttributes: attributes)

        guard let windowRef, let global = windowRef.selectionRectGlobal else { return }
        let local = convertFromGlobal(global, window: windowRef)
        guard local.intersects(bounds) else { return }

        NSColor.systemBlue.withAlphaComponent(0.18).setFill()
        local.fill()
        NSColor.systemBlue.setStroke()
        let path = NSBezierPath(rect: local)
        path.lineWidth = 2
        path.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        windowRef?.selector?.mouseDown(displayID: windowRef?.displayID ?? 0, globalPoint: NSEvent.mouseLocation)
    }

    override func mouseDragged(with event: NSEvent) {
        windowRef?.selector?.mouseDragged(globalPoint: NSEvent.mouseLocation)
    }

    override func mouseUp(with event: NSEvent) {
        windowRef?.selector?.mouseUp(globalPoint: NSEvent.mouseLocation)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            windowRef?.selector?.handleEscape()
            return
        }
        super.keyDown(with: event)
    }

    private func convertFromGlobal(_ global: CGRect, window: NSWindow) -> CGRect {
        let origin = window.frame.origin
        return CGRect(
            x: global.origin.x - origin.x,
            y: global.origin.y - origin.y,
            width: global.width,
            height: global.height
        )
    }
}

/// Click-through border that shows the currently selected capture area.
@MainActor
final class RegionHighlightController {
    private var window: NSWindow?

    func show(region: SelectedRegion) {
        hide()
        let window = NSWindow(
            contentRect: region.appKitGlobalRect.insetBy(dx: -3, dy: -3),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.contentView = HighlightBorderView()
        window.orderFrontRegardless()
        self.window = window
    }

    func hide() {
        window?.orderOut(nil)
        window?.close()
        window = nil
    }
}

private final class HighlightBorderView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.systemGreen.setStroke()
        let path = NSBezierPath(rect: bounds.insetBy(dx: 1.5, dy: 1.5))
        path.lineWidth = 3
        path.stroke()
    }
}
