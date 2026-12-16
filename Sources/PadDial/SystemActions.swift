import AppKit
import ApplicationServices
import CoreAudio
import CoreGraphics
import Foundation
import PadDialCore
import TrackpadBridge

struct ActionResult {
    let message: String
    var level: Double? = nil
    var failed = false
}

enum SystemActions {
    static var trusted: Bool { AXIsProcessTrusted() }
    static func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }
    static func openAccessibility() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    static func execute(_ action: Action, steps: Int, shortcut: String) -> ActionResult {
        let n = min(12, max(1, steps))
        switch action {
        case .none: return ActionResult(message: "Disabled")
        case .volumeUp, .volumeDown:
            let delta = Float(n) * (action == .volumeUp ? 0.035 : -0.035)
            if let value = AudioControl.adjust(delta) {
                return ActionResult(message: "Volume", level: Double(value))
            }
            return media(action == .volumeUp ? 0 : 1, title: action.title, count: n)
        case .brightnessUp, .brightnessDown:
            var value: Float = 0
            let delta = Float(n) * (action == .brightnessUp ? 0.035 : -0.035)
            if pd_change_brightness(delta, &value) {
                return ActionResult(message: "Brightness", level: Double(value))
            }
            return ActionResult(message: "Built-in display brightness unavailable", failed: true)
        case .mute:
            if AudioControl.toggleMute() { return ActionResult(message: "Mute toggled") }
            return media(7, title: "Toggle mute")
        case .previousTrack: return media(18, title: action.title)
        case .nextTrack: return media(17, title: action.title)
        case .playPause: return media(16, title: action.title)
        case .keyboardUp: return media(21, title: action.title, count: n)
        case .keyboardDown: return media(22, title: action.title, count: n)
        case .desktopLeft: return sendKey(123, flags: .maskControl, title: action.title)
        case .desktopRight: return sendKey(124, flags: .maskControl, title: action.title)
        case .missionControl: return sendKey(126, flags: .maskControl, title: action.title)
        case .minimize: return sendKey(46, flags: .maskCommand, title: action.title)
        case .fullscreen: return sendKey(3, flags: [.maskControl, .maskCommand], title: action.title)
        case .customShortcut:
            guard let parsed = Shortcut.parse(shortcut) else {
                return ActionResult(message: "Invalid shortcut. Try cmd+shift+k.", failed: true)
            }
            return sendKey(parsed.code, flags: parsed.flags, title: "Shortcut sent")
        }
    }

    private static func sendKey(_ code: CGKeyCode, flags: CGEventFlags, title: String) -> ActionResult {
        guard trusted else { return ActionResult(message: "Allow Accessibility to send shortcuts", failed: true) }
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false) else {
            return ActionResult(message: "Could not create shortcut event", failed: true)
        }
        down.flags = flags; up.flags = flags
        down.post(tap: .cghidEventTap); up.post(tap: .cghidEventTap)
        return ActionResult(message: title)
    }

    private static func media(_ key: Int, title: String, count: Int = 1) -> ActionResult {
        guard trusted else { return ActionResult(message: "Allow Accessibility for media keys", failed: true) }
        for _ in 0..<min(6, count) {
            for down in [true, false] {
                let state = down ? 0xA : 0xB
                guard let event = NSEvent.otherEvent(with: .systemDefined, location: .zero,
                    modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)), timestamp: 0,
                    windowNumber: 0, context: nil, subtype: 8,
                    data1: (key << 16) | (state << 8), data2: -1),
                    let cg = event.cgEvent else {
                    return ActionResult(message: "Media key unavailable", failed: true)
                }
                cg.post(tap: .cghidEventTap)
            }
        }
        return ActionResult(message: title + " · sent")
    }
}

private enum AudioControl {
    static func output() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                  mScope: kAudioObjectPropertyScopeGlobal,
                                                  mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0,
                                         nil, &size, &device) == noErr, device != 0 else { return nil }
        return device
    }
    // The virtual main volume ('vmvc') preserves balance; fall back to true main and L/R scalar controls.
    static func volumeAddress(_ selector: AudioObjectPropertySelector, _ element: UInt32) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    }
    static func adjust(_ delta: Float32) -> Float32? {
        guard let device = output() else { return nil }
        for selector in [AudioObjectPropertySelector(0x766d7663), kAudioDevicePropertyVolumeScalar] {
            var address = volumeAddress(selector, kAudioObjectPropertyElementMain)
            if let result = change(device, address: &address, delta: delta) { return result }
        }
        var values: [Float32] = []
        for element in [UInt32(1), UInt32(2)] {
            var address = volumeAddress(kAudioDevicePropertyVolumeScalar, element)
            if let result = change(device, address: &address, delta: delta) { values.append(result) }
        }
        return values.isEmpty ? nil : values.reduce(0, +) / Float32(values.count)
    }
    private static func change(_ device: AudioDeviceID, address: inout AudioObjectPropertyAddress, delta: Float32) -> Float32? {
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var settable = DarwinBoolean(false)
        guard AudioObjectIsPropertySettable(device, &address, &settable) == noErr, settable.boolValue else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr, value.isFinite else { return nil }
        value = max(0, min(1, value + delta))
        guard AudioObjectSetPropertyData(device, &address, 0, nil, size, &value) == noErr else { return nil }
        return value
    }
    static func toggleMute() -> Bool {
        guard let device = output() else { return false }
        var address = volumeAddress(kAudioDevicePropertyMute, kAudioObjectPropertyElementMain)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectHasProperty(device, &address),
              AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return false }
        value = value == 0 ? 1 : 0
        return AudioObjectSetPropertyData(device, &address, 0, nil, size, &value) == noErr
    }
}

enum Shortcut {
    // ANSI virtual key codes (physical US-layout positions).
    private static let keys: [String: CGKeyCode] = [
        "a":0,"s":1,"d":2,"f":3,"h":4,"g":5,"z":6,"x":7,"c":8,"v":9,"b":11,
        "q":12,"w":13,"e":14,"r":15,"y":16,"t":17,"1":18,"2":19,"3":20,"4":21,
        "6":22,"5":23,"9":25,"7":26,"8":28,"0":29,"o":31,"u":32,"i":34,"p":35,
        "return":36,"l":37,"j":38,"k":40,"n":45,"m":46,"tab":48,"space":49,
        "delete":51,"escape":53,"left":123,"right":124,"down":125,"up":126,
        "f1":122,"f2":120,"f3":99,"f4":118,"f5":96,"f6":97,"f7":98,"f8":100,
        "f9":101,"f10":109,"f11":103,"f12":111
    ]
    static func parse(_ text: String) -> (code: CGKeyCode, flags: CGEventFlags)? {
        let pieces = text.lowercased().split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard let last = pieces.last, let code = keys[last], pieces.count >= 2 else { return nil }
        var flags = CGEventFlags()
        for modifier in pieces.dropLast() {
            switch modifier {
            case "cmd", "command": flags.insert(.maskCommand)
            case "ctrl", "control": flags.insert(.maskControl)
            case "alt", "option": flags.insert(.maskAlternate)
            case "shift": flags.insert(.maskShift)
            default: return nil
            }
        }
        return (code, flags)
    }
}
