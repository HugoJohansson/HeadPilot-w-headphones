import Foundation

/// 1€ filter: an adaptive low-pass filter for noisy pointing input.
/// Casiez, Roussel & Vogel, "1€ Filter: A Simple Speed-based Low-pass Filter
/// for Noisy Input in Interactive Systems", CHI 2012.
///
/// Slow movement → low cutoff → strong smoothing (removes jitter).
/// Fast movement → higher cutoff → little smoothing (removes lag).
struct OneEuroFilter {
    /// Cutoff (Hz) when the signal is still. Lower = less jitter, more lag.
    var minCutoff: Double
    /// How fast the cutoff rises with speed. Units here: Hz per (deg/s).
    var beta: Double
    /// Cutoff (Hz) used when estimating the derivative.
    var dCutoff: Double

    private var xPrev: Double?
    private var dxPrev = 0.0
    private var tPrev: Double?

    init(minCutoff: Double = 1.0, beta: Double = 0.05, dCutoff: Double = 1.0) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.dCutoff = dCutoff
    }

    private static func alpha(cutoff: Double, dt: Double) -> Double {
        let tau = 1.0 / (2.0 * Double.pi * cutoff)
        return 1.0 / (1.0 + tau / dt)
    }

    mutating func filter(_ x: Double, t: Double) -> Double {
        guard let xp = xPrev, let tp = tPrev else {
            xPrev = x
            tPrev = t
            return x
        }
        guard t > tp else { return xp }

        let dt = t - tp
        let dx = (x - xp) / dt
        let aD = Self.alpha(cutoff: dCutoff, dt: dt)
        let dxHat = aD * dx + (1 - aD) * dxPrev

        let cutoff = minCutoff + beta * abs(dxHat)
        let a = Self.alpha(cutoff: cutoff, dt: dt)
        let xHat = a * x + (1 - a) * xp

        xPrev = xHat
        dxPrev = dxHat
        tPrev = t
        return xHat
    }

    mutating func reset() {
        xPrev = nil
        tPrev = nil
        dxPrev = 0
    }
}
