import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Menu bar app (no Dock icon, no window). Wires motion → pointer and owns the menu.
final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let motion = Motion()
    let pointer = Pointer()
    let defaults = UserDefaults.standard
    var statusItem: NSStatusItem!
    var welcome: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["sensitivity": 1.0, "gestures": true])
        pointer.sensitivity = defaults.double(forKey: "sensitivity")
        pointer.gesturesOn = defaults.bool(forKey: "gestures")

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.menu = NSMenu()
        statusItem.menu?.delegate = self
        updateIcon()

        motion.onSample = { [weak self] in self?.pointer.handle($0) }
        motion.onStateChange = { [weak self] in self?.recenter() }
        addHotKey(kVK_ANSI_M) { [weak self] in self?.toggle() }
        addHotKey(kVK_ANSI_C) { [weak self] in self?.recenter() }

        motion.start()
        // Guide on first launch, and whenever Accessibility is missing (a rebuild resets it).
        if !defaults.bool(forKey: "setupDone") || !isTrusted(prompt: false) {
            _ = isTrusted(prompt: true) // adds AirMouse to the Accessibility list
            showWelcome()
        }
    }

    // MARK: Menu (rebuilt every time it opens)

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: statusText, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        add(menu, pointer.isOn ? "Turn Mouse Mode Off" : "Turn Mouse Mode On", #selector(toggle), key: "m")
        add(menu, "Recenter", #selector(recenter), key: "c")
        menu.addItem(.separator())

        let sensitivity = NSMenu()
        for value in [0.5, 0.75, 1.0, 1.5, 2.0] {
            add(sensitivity, "\(value)×", #selector(setSensitivity), checked: value == pointer.sensitivity)
                .representedObject = value
        }
        menu.addItem(withTitle: "Sensitivity", action: nil, keyEquivalent: "").submenu = sensitivity
        add(menu, "Nod to Click, Shake to Right-Click", #selector(toggleGestures), checked: pointer.gesturesOn)
        menu.addItem(.separator())
        add(menu, "Setup Guide…", #selector(showWelcome))
        add(menu, "Quit AirMouse", #selector(quit))
    }

    var statusText: String {
        switch motion.state {
        case .unsupported: "This Mac can't read headphone motion"
        case .denied: "Motion access denied in Privacy & Security"
        case .waiting: "Waiting for AirPods…"
        case .streaming: pointer.isOn ? "Mouse mode is on" : "AirPods ready"
        }
    }

    @discardableResult
    func add(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "", checked: Bool = false) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = [.control, .option] // only shown; the hot keys do the work
        item.target = self
        item.state = checked ? .on : .off
        return item
    }

    func updateIcon() {
        let name = pointer.isOn ? "cursorarrow.motionlines" : "airpodspro"
        statusItem.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "AirMouse")
    }

    // MARK: Actions

    @objc func toggle() {
        if pointer.isOn {
            pointer.stop()
        } else if isTrusted(prompt: false) {
            motion.recenter()
            pointer.start()
        } else {
            showWelcome()
        }
        updateIcon()
    }

    /// The current head direction now points at the current cursor position.
    @objc func recenter() {
        motion.recenter()
        pointer.recenter()
    }

    @objc func setSensitivity(_ sender: NSMenuItem) {
        pointer.sensitivity = sender.representedObject as! Double
        defaults.set(pointer.sensitivity, forKey: "sensitivity")
        recenter() // otherwise the cursor jumps
    }

    @objc func toggleGestures() {
        pointer.gesturesOn.toggle()
        defaults.set(pointer.gesturesOn, forKey: "gestures")
    }

    @objc func showWelcome() {
        if welcome == nil {
            welcome = NSWindow(contentViewController: NSHostingController(rootView: Welcome(app: self)))
            welcome?.title = "AirMouse"
            welcome?.styleMask = [.titled, .closable]
            welcome?.isReleasedWhenClosed = false
        }
        welcome?.center()
        welcome?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func closeWelcome() {
        defaults.set(true, forKey: "setupDone")
        welcome?.close()
    }

    @objc func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }

    /// Accessibility permission is needed to move the cursor and click.
    func isTrusted(prompt: Bool) -> Bool {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): prompt] as CFDictionary)
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
