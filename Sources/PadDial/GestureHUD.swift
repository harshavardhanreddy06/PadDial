import AppKit
import SwiftUI

final class GestureHUD {
    private var panel: NSPanel?
    private var hideTask: DispatchWorkItem?
    func show(result: ActionResult, symbol: String) {
        let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main
        guard let screen else { return }
        let bounds = screen.visibleFrame
        let size = NSSize(width: 248, height: 96)
        let frame = NSRect(x: bounds.midX - size.width / 2, y: bounds.minY + 50, width: size.width, height: size.height)
        let window = panel ?? NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                      backing: .buffered, defer: false)
        panel = window
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = true
        window.level = .floating; window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.setFrame(frame, display: false)
        window.contentView = NSHostingView(rootView: HUDView(result: result, symbol: symbol))
        window.orderFrontRegardless()
        hideTask?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.panel?.orderOut(nil) }
        hideTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: task)
    }
    func hide() { hideTask?.cancel(); panel?.orderOut(nil) }
}

private struct HUDView: View {
    let result: ActionResult
    let symbol: String
    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 12) {
                Image(systemName: result.failed ? "exclamationmark.triangle.fill" : symbol)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(result.failed ? Color.orange : Color.accentColor)
                VStack(alignment: .leading, spacing: 3) {
                    Text(result.message).font(.system(size: 14, weight: .semibold)).lineLimit(2)
                    if let level = result.level {
                        Text("\(Int((level * 100).rounded()))%").font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            if let level = result.level { ProgressView(value: level).progressViewStyle(.linear) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.primary.opacity(0.09)))
    }
}
