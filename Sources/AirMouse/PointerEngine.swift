import AppKit

/// Turns motion samples into cursor movement and clicks.
///
/// Pipeline: sample (~25 Hz) → 1€ filter → target/velocity
///           → 120 Hz timer interpolates the cursor towards it.
final class PointerEngine {
    // MARK: Tuning (at sensitivity 1.0)

    /// Absolute mode: pixels per degree of rotation.
    private let pixelsPerDegree = 22.0
    /// Joystick mode: angle (deg) around centre that does nothing.
    private let joystickDeadZone = 4.0
    /// Fraction of the remaining distance covered per 120 Hz tick.
    private let smoothing = 0.35

    // MARK: State

    private(set) var isActive = false

    private let cursor = CursorController()
    private let gestures = GestureDetector()
    private var filterH = OneEuroFilter()
    private var filterV = OneEuroFilter()

    private var anchor = CGPoint.zero      // cursor position at angle (0, 0)
    private var target: CGPoint?           // absolute mode: where to go
    private var current = CGPoint.zero     // last position we set
    private var angleH = 0.0, angleV = 0.0 // filtered angles (deg)
    private var preGesturePosition: CGPoint?

    private var timer: Timer?
    private var lastTick: TimeInterval = 0
    private var externalMonitor: Any?

    init() {
        gestures.onGestureCandidate = { [weak self] in
            guard let self else { return }
            self.preGesturePosition = self.current
        }
    }

    // MARK: Lifecycle

    func activate() {
        isActive = true
        recenter()
        lastTick = ProcessInfo.processInfo.systemUptime

        let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t

        // If the real trackpad moves the cursor, shift our frame of reference
        // instead of fighting it.
        externalMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        ) { [weak self] e in
            guard let self,
                  e.cgEvent?.getIntegerValueField(.eventSourceUserData) != CursorController.eventTag
            else { return }
            self.externalMove(dx: e.deltaX, dy: e.deltaY)
        }
    }

    func deactivate() {
        isActive = false
        timer?.invalidate()
        timer = nil
        if let m = externalMonitor { NSEvent.removeMonitor(m) }
        externalMonitor = nil
    }

    /// Current cursor position becomes the centre. Call together with
    /// MotionSource.recenter() so angle zero matches.
    func recenter() {
        current = cursor.position
        anchor = current
        target = nil
        angleH = 0
        angleV = 0
        filterH.reset()
        filterV.reset()
    }

    // MARK: Input

    func handle(_ s: MotionSample) {
        guard isActive else { return }
        let settings = Settings.shared

        if settings.gesturesEnabled, let g = gestures.feed(s) {
            perform(g)
            return
        }

        let h = filterH.filter(s.horizontal, t: s.timestamp)
        let v = filterV.filter(s.vertical, t: s.timestamp)
        angleH = settings.invertX ? -h : h
        angleV = settings.invertY ? -v : v

        if settings.mode == .absolute {
            let k = pixelsPerDegree * settings.sensitivity
            // Positive yaw = turn left → cursor left. Positive pitch = tilt up
            // → cursor up (y grows downwards in global coordinates).
            target = CGPoint(x: anchor.x - angleH * k, y: anchor.y - angleV * k)
        }
    }

    /// Experimental: AirPods stem press → left click.
    func stemPress() {
        guard isActive else { return }
        cursor.click(.left)
    }

    // MARK: Internals

    private func perform(_ g: Gesture) {
        // The gesture itself moved the cursor; put it back before clicking.
        if let p = preGesturePosition {
            cursor.move(to: p)
            current = p
        }
        target = nil
        preGesturePosition = nil
        cursor.click(g == .click ? .left : .right)
    }

    private func externalMove(dx: CGFloat, dy: CGFloat) {
        anchor.x += dx
        anchor.y += dy
        target?.x += dx
        target?.y += dy
        current = cursor.position
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - lastTick, 0.05)
        lastTick = now

        let settings = Settings.shared
        var next = current

        switch settings.mode {
        case .absolute:
            guard let t = target else { return }
            next.x += (t.x - current.x) * smoothing
            next.y += (t.y - current.y) * smoothing
        case .joystick:
            next.x -= joystickSpeed(angleH, gain: settings.sensitivity) * dt
            next.y -= joystickSpeed(angleV, gain: settings.sensitivity) * dt
        }

        next = CursorController.clamp(next)
        if hypot(next.x - current.x, next.y - current.y) > 0.05 {
            cursor.move(to: next)
        }
        current = next
    }

    /// px/s for a given angle. Linear + quadratic term: precise near the
    /// centre, fast when tilted far.
    private func joystickSpeed(_ angle: Double, gain: Double) -> Double {
        let a = abs(angle) - joystickDeadZone
        guard a > 0 else { return 0 }
        let speed = gain * (30 * a + 3 * a * a)
        return angle > 0 ? speed : -speed
    }
}
