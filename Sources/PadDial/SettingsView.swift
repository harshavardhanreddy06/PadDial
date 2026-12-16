import AppKit
import SwiftUI
import PadDialCore

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var selectedEdge: PadDialCore.Edge = .right
    private let teal = Color(red: 0.15, green: 0.72, blue: 0.75)
    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    trackpadSection
                    controlsSection
                    systemSection
                }
                .padding(17)
            }
            Divider()
            footer
        }
        .frame(width: 410, height: 630)
    }

    private var header: some View {
        HStack(spacing: 11) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 42, height: 42)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("PadDial").font(.system(size: 20, weight: .semibold))
                HStack(spacing: 5) {
                    Circle().fill(model.listening ? (model.hasTouch ? Color.green : Color.orange) : Color.secondary)
                        .frame(width: 6, height: 6)
                    Text(model.status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer()
            Toggle("Gestures", isOn: $model.config.enabled)
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
                .help("Enable or pause all edge gestures")
                .accessibilityLabel("Enable edge gestures")
        }
        .padding(15)
    }

    private var trackpadSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("Edge actions").font(.headline)
            PadDiagram(selected: $selectedEdge, width: model.config.safeWidth)
                .frame(height: 144)
            Picker("Edge", selection: $selectedEdge) {
                ForEach(PadDialCore.Edge.allCases) { edge in Text(edge.title).tag(edge) }
            }
            .pickerStyle(.segmented).labelsHidden()
            ForEach(selectedEdge.slots) { slot in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 9) {
                        Image(systemName: slot.symbol).font(.system(size: 13, weight: .semibold))
                            .frame(width: 17)
                            .foregroundStyle(teal)
                        Text(slot.title).font(.system(size: 12, weight: .medium))
                            .frame(width: 72, alignment: .leading)
                        Picker(slot.title, selection: actionBinding(slot)) {
                            ForEach(Action.allCases) { action in Text(action.title).tag(action) }
                        }
                        .labelsHidden().frame(maxWidth: .infinity)
                        Button { model.preview(slot) } label: {
                            Image(systemName: "play.circle").font(.system(size: 16))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .disabled(model.config.action(for: slot) == .none)
                        .help("Execute this action once")
                        .accessibilityLabel("Test " + slot.title)
                    }
                    if model.config.action(for: slot) == .customShortcut {
                        TextField("cmd+shift+k", text: shortcutBinding(slot))
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                            .padding(.leading, 26)
                            .help("Use cmd, ctrl, option, shift and a key, separated by +")
                        let shortcut = model.config.shortcuts[slot] ?? ""
                        if Shortcut.parse(shortcut) == nil {
                            Text("Enter a modifier and key, e.g. cmd+shift+k.")
                                .font(.caption2).foregroundStyle(.orange).padding(.leading, 26)
                        }
                    }
                }
            }
        }
    }

    private func actionBinding(_ slot: Slot) -> Binding<Action> {
        Binding(get: { model.config.action(for: slot) }, set: { model.config.mappings[slot] = $0 })
    }
    private func shortcutBinding(_ slot: Slot) -> Binding<String> {
        Binding(get: { model.config.shortcuts[slot] ?? "" }, set: { model.config.shortcuts[slot] = $0 })
    }
    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Gesture tuning").font(.headline)
            slider(label: "Edge width", value: $model.config.edgeWidth, range: 0.04...0.18,
                   display: "\(Int((model.config.safeWidth * 100).rounded()))%")
            slider(label: "Sensitivity", value: $model.config.sensitivity, range: 0...1,
                   display: "\(Int((model.config.sensitivity * 100).rounded()))%")
            Toggle("Require Option key", isOn: $model.config.optionRequired).toggleStyle(.switch).controlSize(.small)
            Toggle("Show on-screen feedback", isOn: $model.config.feedback).toggleStyle(.switch).controlSize(.small)
            Toggle("Reverse vertical direction", isOn: $model.config.reverseY).toggleStyle(.switch).controlSize(.small)
        }
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
    }
    private func slider(label: String, value: Binding<Double>, range: ClosedRange<Double>, display: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label).font(.subheadline)
                Spacer()
                Text(display).monospacedDigit().font(.caption).foregroundStyle(.secondary)
            }
            Slider(value: value, in: range).accessibilityLabel(label).tint(teal)
        }
    }
    private var systemSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("System").font(.headline)
            Toggle("Launch at login", isOn: Binding(get: { model.loginEnabled }, set: model.setLogin))
                .toggleStyle(.switch).controlSize(.small)
            if !model.loginMessage.isEmpty {
                Text(model.loginMessage).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Accessibility").font(.subheadline)
                    Text(model.accessibility ? "Allowed" : "Needed for shortcuts and media keys")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !model.accessibility { Button("Allow…") { model.requestAccessibility() }.controlSize(.small) }
                Button { model.refreshPermissions() } label: { Image(systemName: "arrow.clockwise") }
                    .controlSize(.small).help("Check permission status")
            }
            HStack {
                Button("Reconnect trackpad") { model.retry() }.controlSize(.small).disabled(!model.config.enabled)
                Spacer()
                Button("Reset defaults") { model.restore() }.controlSize(.small)
            }
            Text("Start a swipe within an edge, away from the corners. Keep one finger on the trackpad.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: model.lastError ? "exclamationmark.circle" : "waveform.path")
                .foregroundStyle(model.lastError ? Color.orange : teal)
            Text(model.lastAction).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.borderless)
                .controlSize(.small)
        }
        .padding(12)
    }
}

private struct PadDiagram: View {
    @Binding var selected: PadDialCore.Edge
    let width: Double
    private let color = Color(red: 0.15, green: 0.72, blue: 0.75)
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width * 0.77
            let h = geo.size.height - 10
            let side = max(22.0, w * CGFloat(width))
            let horizontal = max(20.0, h * CGFloat(width))
            ZStack {
                RoundedRectangle(cornerRadius: 17)
                    .fill(LinearGradient(colors: [Color.primary.opacity(0.065), Color.primary.opacity(0.025)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                VStack(spacing: 5) {
                    Image(systemName: "hand.point.up.left.fill").font(.system(size: 19))
                    Text("Start at an edge").font(.caption2)
                }.foregroundStyle(.secondary)
                HStack {
                    edgeButton(.left, symbol: "arrow.up.arrow.down").frame(width: side, height: h - horizontal * 2 - 8)
                    Spacer()
                    edgeButton(.right, symbol: "arrow.up.arrow.down").frame(width: side, height: h - horizontal * 2 - 8)
                }.padding(.horizontal, 5)
                VStack {
                    edgeButton(.top, symbol: "arrow.left.arrow.right").frame(width: w - side * 2 - 8, height: horizontal)
                    Spacer()
                    edgeButton(.bottom, symbol: "arrow.left.arrow.right").frame(width: w - side * 2 - 8, height: horizontal)
                }.padding(.vertical, 5)
            }
            .frame(width: w, height: h)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func edgeButton(_ edge: PadDialCore.Edge, symbol: String) -> some View {
        Button { selected = edge } label: {
            RoundedRectangle(cornerRadius: 7)
                .fill(selected == edge ? color.opacity(0.28) : Color.primary.opacity(0.065))
                .overlay(Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(selected == edge ? color : Color.secondary))
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(selected == edge ? color.opacity(0.8) : .clear, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 7))
        }.buttonStyle(.plain).accessibilityLabel(edge.title + " edge")
    }
}
