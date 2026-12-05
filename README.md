# AirMouse

**Control your Mac's pointer with AirPods motion.** No extra hardware: AirMouse reads the motion sensors that AirPods use for spatial-audio head tracking and turns rotation into pointer movement. Nod to click, shake to right-click.

> **Status: beta (v0.2.0).** Tested on AirPods Pro. A fun proof of concept, not yet practical for everyday use.

## Requirements

- macOS 14 Sonoma or later
- AirPods with head tracking: AirPods Pro (1st/2nd gen), AirPods 3/4, AirPods Max (some Beats also work)
- Xcode Command Line Tools (`xcode-select --install`)

## Download

1. Download **[AirMouse.zip](https://github.com/HugoJohansson/AirMouse-with-AirPods/releases/latest/download/AirMouse.zip)** and unzip it.
2. Drag **AirMouse** into your **Applications** folder and open it.
3. macOS says it can't check the app for malware, because it isn't signed with a paid Apple developer account. Click **Done**, then open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. You only have to do this once.
4. A setup guide opens and walks you through the rest. Each step ticks itself off when it's done.

Works on Apple Silicon and Intel Macs.

## Build from source

```bash
git clone https://github.com/HugoJohansson/AirMouse-with-AirPods.git
cd AirMouse-with-AirPods
./build.sh
open build/AirMouse.app
```

`build.sh` also creates `build/AirMouse.zip`, the file that is uploaded to Releases.

If the build fails with `redefinition of module 'SwiftBridging'`, your Command Line Tools contain a stale file from an older version. Remove it with `sudo rm /Library/Developer/CommandLineTools/usr/include/swift/module.modulemap` (its replacement, `bridging.modulemap`, is in the same folder), or reinstall the Command Line Tools.

## Usage

AirMouse lives in the menu bar (AirPods icon).

| Action | How |
|---|---|
| Mouse mode on/off | `⌃⌥M` or the menu |
| Recenter (where you look now = where the pointer is now) | `⌃⌥C` |
| Left click | Nod: a quick swing down and back up |
| Right click | Shake: quick left-right-left |
| Double click | Two nods within 0.8 s |

Turning your head past the edge of the screen drags the centre along, like a mouse hitting the edge, so you rarely need to recenter. Moving the real trackpad also works while mouse mode is on.

The menu also has **Sensitivity**, a switch for nod/shake clicks, and the **Setup Guide**. AirPods keep working as normal headphones; turn mouse mode off when you just want to listen.

## How it works

The whole app is six small files in `Sources/`:

| File | Does |
|---|---|
| `Motion.swift` | Reads AirPods motion (`CMHeadphoneMotionManager`, ~25 Hz) and turns it into head angles relative to a centre. |
| `Pointer.swift` | Smooths the angles, moves the cursor, and turns nods and shakes into clicks. |
| `OneEuroFilter.swift` | The smoothing filter. |
| `HotKeys.swift` | The global shortcuts. |
| `Welcome.swift` | The setup guide window. |
| `main.swift` | The menu bar item and its menu. |

```
AirPods ──► Motion: angle from centre (degrees)
               │
               ▼
            Pointer ── nod/shake? ──► click (at the spot where the gesture started)
               │
               ▼
            1€ filter ─► target = centre + angle × pixels per degree
               │
               ▼
            120 Hz timer glides the cursor towards the target
```

Design choices:

- **Angles relative to a centre.** This avoids the ±180° wrap-around of absolute yaw, and recentering cancels the slow drift of the gyroscope.
- **1€ filter** (Casiez et al., CHI 2012). It smooths heavily when you hold still and lightly when you move fast, so you get neither jitter nor lag.
- **120 Hz gliding.** AirPods send only about 25 readings per second, which looks choppy if the cursor jumps straight to each one.
- **Clicks restore the cursor.** A nod moves the pointer before it is recognised, so the click goes where the pointer was when the nod started.
- **Our own events are tagged**, so movement from the real trackpad can be told apart and shifts the centre instead of being fought.
- **No Xcode project or Swift package.** `build.sh` calls `swiftc` directly.

## Test results

Tried in two ways: wearing the AirPods and steering with the head, and holding a single AirPod in the hand. The app is currently more of a gimmick than a usable pointing device.

The likely cause (a hypothesis, not yet measured) is that the motion data rate, about 25 readings per second, is too low to give the fine control that a trackpad offers.

## Known limitations

- Navigation is difficult: even simple tasks such as opening and closing an application are hard.
- Control is not yet as sensitive or precise as a trackpad. Tuning values are at the top of `Pointer.swift`.
- No drag-and-drop or scrolling yet.
- Rebuilding changes the ad-hoc signature, so you may need to re-grant Accessibility.

## License

MIT, see [LICENSE](LICENSE).
