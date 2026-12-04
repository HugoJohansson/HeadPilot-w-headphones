import SwiftUI

/// Setup guide: three steps that tick themselves off, then how to use AirMouse.
struct Welcome: View {
    let app: App

    var body: some View {
        // Re-check permissions and connection twice a second.
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            VStack(alignment: .leading, spacing: 18) {
                Text("Welcome to AirMouse").font(.largeTitle.bold())
                Text("Control the pointer by moving your head.").foregroundStyle(.secondary)

                step(1, "Allow AirMouse to control the pointer", done: app.isTrusted(prompt: false),
                     info: "Turn on AirMouse under Accessibility. Already on but nothing happens? Remove it with − and add it again.",
                     button: "Open Settings", action: app.openAccessibility)
                step(2, "Put in your AirPods", done: app.motion.state == .streaming,
                     info: airPodsInfo, button: nil, action: {})
                step(3, "Turn on mouse mode", done: app.pointer.isOn,
                     info: "Press ⌃⌥M (Control-Option-M) any time to turn it on or off.",
                     button: "Turn On", action: app.toggle)

                Divider()
                Text("How to use it").font(.headline)
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    row("Move the pointer", "Turn your head")
                    row("Click", "Nod: quick down and back up")
                    row("Double-click", "Two nods")
                    row("Right-click", "Shake: quick left-right-left")
                    row("Pointer drifted?", "⌃⌥C recenters it where you look")
                }

                HStack {
                    Text("Find this guide again under the AirPods icon in the menu bar.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    Button("Done") { app.closeWelcome() }.keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
            .frame(width: 520)
        }
    }

    private var airPodsInfo: String {
        switch app.motion.state {
        case .unsupported: "This Mac can't read headphone motion. It needs macOS 14 and AirPods Pro, AirPods 3/4 or AirPods Max."
        case .denied: "Motion access was turned off. Allow AirMouse in System Settings → Privacy & Security."
        case .waiting: "Connect AirPods with head tracking (Pro, 3, 4 or Max) and put them in your ears."
        case .streaming: "Connected."
        }
    }

    private func step(_ n: Int, _ title: String, done: Bool, info: String,
                      button: String?, action: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(n).circle")
                .font(.title2).foregroundStyle(done ? .green : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(info).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if let button, !done { Button(button, action: action) }
        }
    }

    private func row(_ what: String, _ how: String) -> some View {
        GridRow {
            Text(what).bold()
            Text(how)
        }
    }
}
