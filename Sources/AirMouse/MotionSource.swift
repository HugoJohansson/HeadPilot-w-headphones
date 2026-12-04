import CoreMotion
import Foundation

/// One motion reading, already mapped to screen axes and expressed in degrees.
struct MotionSample {
    /// Horizontal angle relative to the reference orientation (degrees).
    let horizontal: Double
    /// Vertical angle relative to the reference orientation (degrees).
    let vertical: Double
    /// Angular rate around the horizontal-driving axis (deg/s).
    let horizontalRate: Double
    /// Angular rate around the vertical-driving axis (deg/s).
    let verticalRate: Double
    /// Sensor timestamp (seconds).
    let timestamp: TimeInterval
}

/// Wraps CMHeadphoneMotionManager (AirPods Pro / 3 / 4 / Max, macOS 14+).
final class MotionSource: NSObject, CMHeadphoneMotionManagerDelegate {
    enum State: Equatable {
        case unavailable, notAuthorized, waiting, connected, streaming
    }

    var onSample: ((MotionSample) -> Void)?
    var onStateChange: ((State) -> Void)?

    private(set) var state: State = .waiting {
        didSet { if state != oldValue { onStateChange?(state) } }
    }

    private let manager = CMHeadphoneMotionManager()
    private var reference: CMAttitude?
    private var needsRecenter = true

    override init() {
        super.init()
        manager.delegate = self
    }

    func start() {
        guard manager.isDeviceMotionAvailable else {
            state = .unavailable
            return
        }
        switch CMHeadphoneMotionManager.authorizationStatus() {
        case .denied, .restricted:
            state = .notAuthorized
            return
        default:
            break
        }
        state = .waiting
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self else { return }
            if let error {
                NSLog("AirMouse: motion error: \(error.localizedDescription)")
                if CMHeadphoneMotionManager.authorizationStatus() == .denied {
                    self.state = .notAuthorized
                }
                return
            }
            if let motion { self.handle(motion) }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }

    /// The next sample becomes the new "zero" orientation.
    func recenter() {
        needsRecenter = true
    }

    private func handle(_ m: CMDeviceMotion) {
        state = .streaming

        if needsRecenter || reference == nil {
            reference = (m.attitude.copy() as! CMAttitude)
            needsRecenter = false
        }

        // Attitude relative to the reference. Working relative to a reference
        // avoids the ±180° wrap-around of absolute yaw and cancels slow drift
        // every time the user recenters.
        let att = m.attitude.copy() as! CMAttitude
        if let reference { att.multiply(byInverseOf: reference) }

        let deg = 180.0 / Double.pi
        let r = m.rotationRate
        let h, v, hr, vr: Double
        switch Settings.shared.axes {
        case .yawPitch:  (h, v, hr, vr) = (att.yaw, att.pitch, r.z, r.x)
        case .rollPitch: (h, v, hr, vr) = (att.roll, att.pitch, r.y, r.x)
        case .yawRoll:   (h, v, hr, vr) = (att.yaw, att.roll, r.z, r.y)
        }

        onSample?(MotionSample(
            horizontal: h * deg,
            vertical: v * deg,
            horizontalRate: hr * deg,
            verticalRate: vr * deg,
            timestamp: m.timestamp
        ))
    }

    // MARK: CMHeadphoneMotionManagerDelegate (may arrive off the main thread)

    func headphoneMotionManagerDidConnect(_ manager: CMHeadphoneMotionManager) {
        DispatchQueue.main.async {
            self.state = .connected
            self.needsRecenter = true
        }
    }

    func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) {
        DispatchQueue.main.async { self.state = .waiting }
    }
}
