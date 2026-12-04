import Carbon.HIToolbox

private var hotKeyActions: [UInt32: () -> Void] = [:]

/// Registers the global shortcut ⌃⌥ + key. The Carbon API needs no extra permission.
func addHotKey(_ keyCode: Int, action: @escaping () -> Void) {
    if hotKeyActions.isEmpty {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            hotKeyActions[id.id]?()
            return noErr
        }, 1, &spec, nil, nil)
    }
    let id = UInt32(hotKeyActions.count + 1)
    hotKeyActions[id] = action
    var ref: EventHotKeyRef?
    RegisterEventHotKey(UInt32(keyCode), UInt32(controlKey | optionKey),
                        EventHotKeyID(signature: 0x4152_4D53, id: id), GetApplicationEventTarget(), 0, &ref)
}
