import AppKit
import Carbon.HIToolbox

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let motion = MotionSource()
    private let engine = PointerEngine()
    private let stem = StemClick()
    private let settings = Settings.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self // rebuilt every time it opens
        statusItem.menu = menu
        updateIcon()

        motion.onSample = { [weak self] in self?.engine.handle($0) }
        motion.onStateChange = { [weak self] _ in self?.updateIcon() }
        stem.onPress = { [weak self] in self?.engine.stemPress() }

        let mods = controlKey | optionKey
        HotKeys.shared.register(keyCode: kVK_ANSI_M, modifiers: mods, id: 1) { [weak self] in
            self?.toggleMouseMode()
        }
        HotKeys.shared.register(keyCode: kVK_ANSI_C, modifiers: mods, id: 2) { [weak self] in
            self?.recenter()
        }

        _ = CursorController.hasAccessibility(prompt: true)
        motion.start()
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(NSMenuItem(title: statusText, action: nil, keyEquivalent: ""))
        menu.addItem(.separator())

        menu.addItem(item(engine.isActive ? "Turn mouse mode off   ⌃⌥M" : "Turn mouse mode on   ⌃⌥M",
                          #selector(toggleMouseMode)))
        menu.addItem(item("Recenter   ⌃⌥C", #selector(recenter)))
        menu.addItem(.separator())

        menu.addItem(submenu("Mode", PointerMode.allCases.map {
            item($0.title, #selector(setMode(_:)), checked: settings.mode == $0, rep: $0.rawValue)
        }))
        menu.addItem(submenu("Axes", AxisMapping.allCases.map {
            item($0.title, #selector(setAxes(_:)), checked: settings.axes == $0, rep: $0.rawValue)
        }))
        menu.addItem(submenu("Sensitivity", Settings.sensitivities.map {
            item("\($0)×", #selector(setSensitivity(_:)), checked: settings.sensitivity == $0, rep: $0)
        }))
        menu.addItem(item("Invert X", #selector(toggleInvertX), checked: settings.invertX))
        menu.addItem(item("Invert Y", #selector(toggleInvertY), checked: settings.invertY))
        menu.addItem(.separator())

        menu.addItem(item("Gestures (nod = click, shake = right click)",
                          #selector(toggleGestures), checked: settings.gesturesEnabled))
        menu.addItem(item("Stem press = click (experimental)",
                          #selector(toggleStemClick), checked: settings.stemClickEnabled))
        menu.addItem(.separator())

        menu.addItem(item("Open Accessibility settings…", #selector(openAccessibility)))
        menu.addItem(item("Quit AirMouse", #selector(quit)))
    }

    private var statusText: String {
        switch motion.state {
        case .unavailable:   return "Headphone motion not available"
        case .notAuthorized: return "Motion access denied (Privacy & Security)"
        case .waiting:       return "Waiting for AirPods…"
        case .connected:     return "AirPods connected, no motion data yet"
        case .streaming:     return engine.isActive ? "Mouse mode ON" : "Receiving motion data"
        }
    }

    private func item(_ title: String, _ action: Selector, checked: Bool = false, rep: Any? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        i.state = checked ? .on : .off
        i.representedObject = rep
        return i
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        items.forEach { sub.addItem($0) }
        parent.submenu = sub
        return parent
    }

    private func updateIcon() {
        let symbol = engine.isActive ? "cursorarrow.motionlines" : "airpodspro"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "AirMouse")
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    // MARK: Actions

    @objc private func toggleMouseMode() {
        if engine.isActive {
            engine.deactivate()
            stem.disable()
        } else {
            guard CursorController.hasAccessibility(prompt: true) else {
                showAlert("AirMouse needs Accessibility permission to move the pointer.",
                          "Allow it in System Settings → Privacy & Security → Accessibility, then try again.")
                return
            }
            motion.recenter()
            engine.activate()
            if settings.stemClickEnabled { stem.enable() }
        }
        updateIcon()
    }

    @objc private func recenter() {
        motion.recenter()
        if engine.isActive { engine.recenter() }
    }

    @objc private func setMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let m = PointerMode(rawValue: raw) else { return }
        settings.mode = m
        recenter()
    }

    @objc private func setAxes(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let a = AxisMapping(rawValue: raw) else { return }
        settings.axes = a
        recenter()
    }

    @objc private func setSensitivity(_ sender: NSMenuItem) {
        guard let v = sender.representedObject as? Double else { return }
        settings.sensitivity = v
    }

    @objc private func toggleInvertX() { settings.invertX.toggle() }
    @objc private func toggleInvertY() { settings.invertY.toggle() }
    @objc private func toggleGestures() { settings.gesturesEnabled.toggle() }

    @objc private func toggleStemClick() {
        settings.stemClickEnabled.toggle()
        guard engine.isActive else { return }
        settings.stemClickEnabled ? stem.enable() : stem.disable()
    }

    @objc private func openAccessibility() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        engine.deactivate()
        stem.disable()
        motion.stop()
        NSApp.terminate(nil)
    }

    private func showAlert(_ message: String, _ info: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = message
        a.informativeText = info
        a.runModal()
    }
}
