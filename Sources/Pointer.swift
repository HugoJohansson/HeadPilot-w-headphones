import AppKit

/// Moves the cursor with the head, and clicks on nods and shakes.
///
/// AirPods send about 25 readings per second. Each one is smoothed and sets a
/// target; a 120 Hz timer glides the cursor towards it so movement looks fluid.
final class Pointer {
    var sensitivity = 1.0
    var gesturesOn = true
    private(set) var isOn = false

    private let pixelsPerDegree = 22.0
    private let glide = 0.35       // share of the remaining distance covered per tick
    private let swingSpeed = 120.0 // degrees/second; faster counts as a gesture swing

    private var filterX = OneEuroFilter(), filterY = OneEuroFilter()
    private var anchor = CGPoint.zero  // cursor position when the head is at angle 0
    private var target = CGPoint.zero  // where the cursor is heading
    private var current = CGPoint.zero // where we last put the cursor
    private var timer: Timer?
    private var trackpadMonitor: Any?

    // Gesture state
    private var nod: (t: Double, up: Bool)?
    private var shake: [(t: Double, right: Bool)] = []
    private var beforeGesture = CGPoint.zero // where to click: a nod moves the cursor before it is recognised
    private var quietUntil = 0.0
    private var lastClick = 0.0

    func start() {
        isOn = true
        recenter()
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        // When the real trackpad or mouse moves the cursor, move our centre along instead of fighting it.
        trackpadMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]) { [weak self] e in
            guard let self, e.cgEvent?.getIntegerValueField(.eventSourceUserData) != ourTag else { return }
            anchor.x += e.deltaX; anchor.y += e.deltaY
            target.x += e.deltaX; target.y += e.deltaY
            current = cursorPosition()
        }
    }

    func stop() {
        isOn = false
        timer?.invalidate()
        if let trackpadMonitor { NSEvent.removeMonitor(trackpadMonitor) }
    }

    /// Angle 0 now means "where the cursor is right now".
    func recenter() {
        current = cursorPosition()
        anchor = current
        target = current
        filterX = OneEuroFilter()
        filterY = OneEuroFilter()
        nod = nil
        shake = []
    }

    func handle(_ s: Sample) {
        guard isOn else { return }
        if gesturesOn, let button = gesture(s) {
            click(button)
            return
        }

        let k = pixelsPerDegree * sensitivity
        let wanted = CGPoint(x: anchor.x + filterX.filter(s.x, at: s.t) * k,
                             y: anchor.y + filterY.filter(s.y, at: s.t) * k)
        // Turning past the screen edge drags the centre along, like a mouse hitting the edge.
        target = clampToScreens(wanted)
        anchor.x += target.x - wanted.x
        anchor.y += target.y - wanted.y
    }

    private func tick() {
        let next = CGPoint(x: current.x + (target.x - current.x) * glide,
                           y: current.y + (target.y - current.y) * glide)
        if hypot(next.x - current.x, next.y - current.y) > 0.05 {
            post(.mouseMoved, at: next)
        }
        current = next
    }

    /// Nod (quick swing down and back up, or up and back down) → left click.
    /// Shake (quick left-right-left) → right click.
    private func gesture(_ s: Sample) -> CGMouseButton? {
        guard s.t > quietUntil else { return nil }
        if let n = nod, s.t - n.t > 0.35 { nod = nil }
        shake.removeAll { s.t - $0.t > 0.6 }
        if nod == nil && shake.isEmpty { beforeGesture = current }

        var result: CGMouseButton?
        if abs(s.yRate) > swingSpeed {
            let up = s.yRate < 0
            if let n = nod { if n.up != up { result = .left } } else { nod = (s.t, up) }
        }
        if abs(s.xRate) > swingSpeed {
            let right = s.xRate > 0
            if shake.last?.right != right { shake.append((s.t, right)) }
            if shake.count >= 3 { result = .right }
        }
        if result != nil {
            nod = nil
            shake = []
            quietUntil = s.t + 0.25 // let the head settle
        }
        return result
    }

    private func click(_ button: CGMouseButton) {
        current = beforeGesture
        target = beforeGesture
        post(.mouseMoved, at: current)

        // Two nods within 0.8 s = double click.
        let now = ProcessInfo.processInfo.systemUptime
        let isDouble = button == .left && now - lastClick < 0.8
        lastClick = button == .left && !isDouble ? now : 0

        let (down, up): (CGEventType, CGEventType) = button == .left
            ? (.leftMouseDown, .leftMouseUp) : (.rightMouseDown, .rightMouseUp)
        for type in [down, up] {
            post(type, at: current, button: button, clicks: isDouble ? 2 : 1)
        }
    }
}

// MARK: - Cursor helpers

/// Marks the events we post, so we can tell them apart from the real trackpad.
private let ourTag: Int64 = 0x4152_4D53 // "ARMS"

private func post(_ type: CGEventType, at p: CGPoint, button: CGMouseButton = .left, clicks: Int64 = 1) {
    let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: button)
    e?.setIntegerValueField(.eventSourceUserData, value: ourTag)
    if type != .mouseMoved { e?.setIntegerValueField(.mouseEventClickState, value: clicks) }
    e?.post(tap: .cghidEventTap)
}

private func cursorPosition() -> CGPoint {
    CGEvent(source: nil)?.location ?? .zero
}

/// Keeps a point inside the box around all displays.
private func clampToScreens(_ p: CGPoint) -> CGPoint {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16)
    var count: UInt32 = 0
    CGGetActiveDisplayList(16, &ids, &count)
    let box = ids.prefix(Int(count)).reduce(CGRect.null) { $0.union(CGDisplayBounds($1)) }
    guard !box.isNull else { return p }
    return CGPoint(x: min(max(p.x, box.minX), box.maxX - 1),
                   y: min(max(p.y, box.minY), box.maxY - 1))
}
