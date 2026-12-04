import Foundation

/// How sensor angles are turned into pointer movement.
enum PointerMode: String, CaseIterable {
    /// Angle maps to a position, like a laser pointer.
    case absolute
    /// Angle maps to a velocity, like a joystick.
    case joystick

    var title: String {
        switch self {
        case .absolute: return "Pointer (angle → position)"
        case .joystick: return "Joystick (angle → speed)"
        }
    }
}

/// Which rotation axes drive horizontal / vertical movement.
/// Worn in the ear, yaw + pitch is natural. Held in the hand the AirPod
/// sits in an arbitrary orientation, so the other pairs may feel better.
enum AxisMapping: String, CaseIterable {
    case yawPitch, rollPitch, yawRoll

    var title: String {
        switch self {
        case .yawPitch: return "Yaw → X, Pitch → Y (worn)"
        case .rollPitch: return "Roll → X, Pitch → Y"
        case .yawRoll: return "Yaw → X, Roll → Y"
        }
    }
}

/// User settings persisted in UserDefaults.
final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    static let sensitivities: [Double] = [0.5, 0.75, 1.0, 1.5, 2.0]

    var mode: PointerMode {
        get { PointerMode(rawValue: d.string(forKey: "mode") ?? "") ?? .absolute }
        set { d.set(newValue.rawValue, forKey: "mode") }
    }

    var axes: AxisMapping {
        get { AxisMapping(rawValue: d.string(forKey: "axes") ?? "") ?? .yawPitch }
        set { d.set(newValue.rawValue, forKey: "axes") }
    }

    var sensitivity: Double {
        get { d.object(forKey: "sensitivity") as? Double ?? 1.0 }
        set { d.set(newValue, forKey: "sensitivity") }
    }

    var invertX: Bool {
        get { d.bool(forKey: "invertX") }
        set { d.set(newValue, forKey: "invertX") }
    }

    var invertY: Bool {
        get { d.bool(forKey: "invertY") }
        set { d.set(newValue, forKey: "invertY") }
    }

    var gesturesEnabled: Bool {
        get { d.object(forKey: "gestures") as? Bool ?? true }
        set { d.set(newValue, forKey: "gestures") }
    }

    var stemClickEnabled: Bool {
        get { d.bool(forKey: "stemClick") }
        set { d.set(newValue, forKey: "stemClick") }
    }
}
