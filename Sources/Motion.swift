import CoreMotion

/// One AirPods reading, already in screen terms (x grows to the right, y grows downwards).
struct Sample {
    var x, y: Double         // head angle from the centre, degrees
    var xRate, yRate: Double // how fast the head turns, degrees/second
    var t: Double            // timestamp, seconds
}

/// Reads AirPods head tracking (the sensors used for spatial audio).
final class Motion: NSObject, CMHeadphoneMotionManagerDelegate {
    enum State { case unsupported, denied, waiting, streaming }

    var onSample: (Sample) -> Void = { _ in }
    var onStateChange: () -> Void = {}
    private(set) var state = State.waiting {
        didSet { if state != oldValue { onStateChange() } }
    }

    private let manager = CMHeadphoneMotionManager()
    private var centre: CMAttitude? // head orientation that counts as angle 0

    func start() {
        guard manager.isDeviceMotionAvailable else {
            state = .unsupported
            return
        }
        manager.delegate = self
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self else { return }
            if let motion {
                handle(motion)
            } else if CMHeadphoneMotionManager.authorizationStatus() == .denied {
                state = .denied
            }
        }
    }

    /// The next reading becomes the new centre.
    func recenter() {
        centre = nil
    }

    private func handle(_ m: CMDeviceMotion) {
        state = .streaming
        if centre == nil { centre = m.attitude }

        // Angles relative to the centre: no ±180° wrap-around, and recentering cancels gyro drift.
        let a = m.attitude.copy() as! CMAttitude
        a.multiply(byInverseOf: centre!)

        // Turning left = positive yaw, looking up = positive pitch; the screen wants the opposite.
        let deg = 180 / Double.pi
        onSample(Sample(x: -a.yaw * deg, y: -a.pitch * deg,
                        xRate: -m.rotationRate.z * deg, yRate: -m.rotationRate.x * deg,
                        t: m.timestamp))
    }

    func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) {
        DispatchQueue.main.async { self.state = .waiting }
    }
}
