import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = AppModel()
    private var item: NSStatusItem?
    private let popover = NSPopover()
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item?.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.toolTip = "PadDial"
            button.setAccessibilityLabel("PadDial settings")
        }
        popover.contentSize = NSSize(width: 410, height: 630)
        popover.behavior = .transient
        popover.delegate = self
        popover.contentViewController = NSHostingController(rootView: SettingsView(model: model))
        model.onStatusChange = { [weak self] in self?.updateIcon() }
        model.launch()
        updateIcon()
    }
    func updateIcon() {
        let active = model.config.enabled && model.listening
        let image = NSImage(size: NSSize(width: 19, height: 17), flipped: false) { rect in
            NSColor.black.setStroke()
            let outline = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 2, width: 16, height: 13), xRadius: 3, yRadius: 3)
            outline.lineWidth = 1.4; outline.stroke()
            if active {
                let edges = NSBezierPath()
                edges.move(to: NSPoint(x: 4, y: 5)); edges.line(to: NSPoint(x: 4, y: 12))
                edges.move(to: NSPoint(x: 15, y: 5)); edges.line(to: NSPoint(x: 15, y: 12))
                edges.lineWidth = 1.6; edges.lineCapStyle = .round; edges.stroke()
            } else {
                let slash = NSBezierPath()
                slash.move(to: NSPoint(x: 5, y: 4)); slash.line(to: NSPoint(x: 14, y: 13))
                slash.lineWidth = 1.5; slash.stroke()
            }
            return true
        }
        image.isTemplate = true
        item?.button?.image = image
        item?.button?.toolTip = "PadDial — " + model.status
    }
    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown { popover.performClose(sender); return }
        guard let button = item?.button else { return }
        model.refreshPermissions()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
    func applicationWillTerminate(_ notification: Notification) { model.shutdown() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
