import Foundation

/// 1€ filter (Casiez, Roussel & Vogel, CHI 2012): smooths a lot when the head
/// is still (no jitter) and little when it moves fast (no lag).
struct OneEuroFilter {
    var minCutoff = 1.0 // Hz when still: lower = steadier but laggier
    var beta = 0.05     // how quickly smoothing drops as speed rises

    private var value: Double?
    private var speed = 0.0
    private var time = 0.0

    mutating func filter(_ x: Double, at t: Double) -> Double {
        guard let previous = value else {
            value = x
            time = t
            return x
        }
        let dt = t - time
        guard dt > 0 else { return previous }

        speed = Self.lowPass(speed, (x - previous) / dt, cutoff: 1, dt: dt)
        let smoothed = Self.lowPass(previous, x, cutoff: minCutoff + beta * abs(speed), dt: dt)
        value = smoothed
        time = t
        return smoothed
    }

    private static func lowPass(_ old: Double, _ new: Double, cutoff: Double, dt: Double) -> Double {
        let a = 1 / (1 + 1 / (2 * .pi * cutoff * dt))
        return old + a * (new - old)
    }
}
