import AppKit
import ApplicationServices
import CoreGraphics

/// Moves the system cursor and posts clicks via synthetic CGEvents.
/// Requires Accessibility permission.
final class CursorController {
    /// Stamped on every event we post, so we can tell our own movement
    /// apart from the real trackpad/mouse.
    static let eventTag: Int64 = 0x4152_4D53 // "ARMS"

    private var lastClickTime: TimeInterval = 0
    private var lastClickPos = CGPoint.zero
    private var clickCount: Int64 = 0

    static func hasAccessibility(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    /// Current cursor position in global display coordinates (origin top-left).
    var position: CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    /// Bounding box of all active displays.
    static var desktopBounds: CGRect {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        return ids.map { CGDisplayBounds($0) }.reduce(CGRect.null) { $0.union($1) }
    }

    static func clamp(_ p: CGPoint) -> CGPoint {
        let b = desktopBounds
        guard !b.isNull else { return p }
        return CGPoint(x: min(max(p.x, b.minX), b.maxX - 1),
                       y: min(max(p.y, b.minY), b.maxY - 1))
    }

    func move(to p: CGPoint) {
        let e = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
                        mouseCursorPosition: p, mouseButton: .left)
        e?.setIntegerValueField(.eventSourceUserData, value: Self.eventTag)
        e?.post(tap: .cghidEventTap)
    }

    func click(_ button: CGMouseButton) {
        let p = position
        let now = ProcessInfo.processInfo.systemUptime

        // Two clicks close in time and space become a double click.
        if button == .left,
           now - lastClickTime < NSEvent.doubleClickInterval,
           hypot(p.x - lastClickPos.x, p.y - lastClickPos.y) < 6 {
            clickCount += 1
        } else {
            clickCount = 1
        }
        lastClickTime = now
        lastClickPos = p

        let types: (CGEventType, CGEventType) = button == .left
            ? (.leftMouseDown, .leftMouseUp)
            : (.rightMouseDown, .rightMouseUp)

        for type in [types.0, types.1] {
            let e = CGEvent(mouseEventSource: nil, mouseType: type,
                            mouseCursorPosition: p, mouseButton: button)
            e?.setIntegerValueField(.mouseEventClickState,
                                    value: button == .left ? clickCount : 1)
            e?.setIntegerValueField(.eventSourceUserData, value: Self.eventTag)
            e?.post(tap: .cghidEventTap)
        }
    }
}
