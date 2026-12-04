import Foundation

enum Gesture {
    case click       // nod: quick swing one way and back
    case rightClick  // shake: three quick alternating horizontal swings
}

/// Detects click gestures from angular rate (deg/s).
///
/// A gesture is a fast back-and-forth movement. Fast single-direction
/// movements are ordinary pointing and are ignored.
final class GestureDetector {
    /// Angular rate that counts as a "swing" (deg/s).
    var threshold = 120.0
    /// Max time between the two swings of a nod (s).
    var nodWindow = 0.35
    /// Max duration of a shake (s).
    var shakeWindow = 0.6
    /// Dead time after a gesture, so the return swing is not re-detected (s).
    var cooldown = 0.4

    /// Fired when a fast swing begins, so the caller can remember where the
    /// cursor was before the gesture moved it.
    var onGestureCandidate: (() -> Void)?

    private var nodStart: TimeInterval?
    private var nodSign = 0.0
    private var shakeSwings: [(t: TimeInterval, sign: Double)] = []
    private var cooldownUntil: TimeInterval = 0

    func feed(_ s: MotionSample) -> Gesture? {
        let t = s.timestamp
        guard t >= cooldownUntil else { return nil }

        // Shake → right click
        shakeSwings.removeAll { t - $0.t > shakeWindow }
        if abs(s.horizontalRate) > threshold {
            let sign: Double = s.horizontalRate > 0 ? 1 : -1
            if shakeSwings.last?.sign != sign {
                if shakeSwings.isEmpty { onGestureCandidate?() }
                shakeSwings.append((t, sign))
            }
            if shakeSwings.count >= 3 {
                reset(at: t)
                return .rightClick
            }
        }

        // Nod → left click
        if let start = nodStart, t - start > nodWindow { nodStart = nil }
        if abs(s.verticalRate) > threshold {
            let sign: Double = s.verticalRate > 0 ? 1 : -1
            if nodStart != nil, sign == -nodSign {
                reset(at: t)
                return .click
            }
            if nodStart == nil {
                nodStart = t
                nodSign = sign
                onGestureCandidate?()
            }
        }
        return nil
    }

    private func reset(at t: TimeInterval) {
        nodStart = nil
        shakeSwings.removeAll()
        cooldownUntil = t + cooldown
    }
}
