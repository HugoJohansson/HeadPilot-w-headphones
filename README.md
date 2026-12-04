# AirMouse

**Control your Mac's pointer with AirPods motion.** No extra hardware: AirMouse reads the motion sensors that AirPods use for spatial-audio head tracking and turns rotation into pointer movement. Nod to click, shake to right-click.

> **Status: beta (v0.1.0).** Written but not yet tested on real hardware. Expect rough edges.

## Requirements

- macOS 14 Sonoma or later
- AirPods with head tracking: AirPods Pro (1st/2nd gen), AirPods 3/4, AirPods Max (some Beats also work)
- Xcode Command Line Tools (`xcode-select --install`)

## Build & run

```bash
git clone https://github.com/HugoJohansson/AirMouse-with-AirPods.git
cd AirMouse-with-AirPods
./build.sh
open build/AirMouse.app
```

On first run, macOS asks for:

1. **Accessibility**, needed to move the pointer and click (System Settings → Privacy & Security → Accessibility).
2. **Motion access** for headphone motion.

## Usage

AirMouse lives in the menu bar (AirPods icon).

| Action | How |
|---|---|
| Mouse mode on/off | `⌃⌥M` or the menu |
| Recenter (current orientation = current pointer position) | `⌃⌥C` |
| Left click | Nod: a quick swing down and back up |
| Right click | Shake: quick left-right-left |
| Double click | Two nods in quick succession |

AirPods keep working as normal headphones. Audio is unaffected. Turn mouse mode off when you just want to listen, or the pointer will follow your head.

### Settings (menu bar)

- **Mode.** *Pointer*: angle maps to position, like a laser pointer. *Joystick*: angle maps to speed, so tilt further to move faster.
- **Axes.** Choose which rotations drive X and Y. Useful when holding an AirPod in the hand.
- **Sensitivity**, **Invert X/Y**
- **Gestures.** Turn nod/shake clicking on or off.
- **Stem press = click (experimental).** See limitations.

### Experimental: holding an AirPod in your hand

Apple only streams motion data while the AirPod believes it is in an ear (optical skin sensor). Covering the sensor with a finger *may* trick it. Try the *Axes* options and *Joystick* mode to find what feels natural.

## How it works

```
AirPods IMU ──► CMHeadphoneMotionManager (~25 Hz)
                    │  attitude relative to a reference (recenter)
                    ▼
              Axis mapping (yaw/pitch/roll → X/Y), degrees
                    │
        ┌───────────┴───────────┐
        ▼                       ▼
  GestureDetector          1€ filter (per axis)
  (angular rate)                │
        │               Pointer: target = anchor + k·angle
        │               Joystick: velocity = f(angle − dead zone)
        ▼                       ▼
  CGEvent click ◄──── 120 Hz timer interpolates cursor ──► CGEvent move
```

## Design decisions

- **Relative attitude.** Every sample is expressed relative to a reference orientation (`CMAttitude.multiply(byInverseOf:)`). This avoids the ±180° wrap-around of absolute yaw, and recentering cancels the slow yaw drift that a gyroscope without a magnetometer accumulates.
- **1€ filter** (Casiez et al., CHI 2012). A plain low-pass filter forces a trade-off between jitter and lag. The 1€ filter adapts its cutoff to speed: heavy smoothing when you hold still, little when you move fast.
- **120 Hz interpolation.** AirPods deliver about 25 Hz. Moving the cursor only at that rate looks choppy, so a 120 Hz timer glides the cursor towards the latest target.
- **Gestures restore the cursor.** A nod moves the pointer before it is recognised as a click. The detector remembers the position from the start of the swing and clicks there.
- **Coexists with the trackpad.** Our synthetic events are tagged (`eventSourceUserData`). Untagged movement comes from your real mouse or trackpad and shifts the anchor instead of being fought.
- **Carbon hot keys.** Global shortcuts without the extra Input Monitoring permission that an event tap would need.
- **Swift Package + build script** instead of an Xcode project: small, diff-friendly, builds from the terminal.

## Known limitations

- **Not tested on hardware yet**, so tuning constants (`PointerEngine.swift`, `GestureDetector.swift`) are first guesses.
- Precision is below a real mouse. Fine for navigation, weaker for detail work.
- Stem-press clicking relies on AirMouse being the "Now Playing" app. If music is playing, macOS may route the press to the music app.
- Clamping uses the bounding box of all displays, so with displays of different sizes the cursor can aim at an empty corner (macOS then keeps it on screen).
- No drag-and-drop yet.
- Rebuilding changes the ad-hoc signature, so you may need to re-grant Accessibility.

## Roadmap

- [ ] Test and tune on AirPods Pro (1st gen)
- [ ] Drag (hold gesture)
- [ ] Scroll mode
- [ ] Calibration wizard and settings window
- [ ] Per-display mapping

## License

MIT, see [LICENSE](LICENSE).
