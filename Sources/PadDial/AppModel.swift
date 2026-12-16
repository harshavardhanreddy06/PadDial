import AppKit
import Combine
import Foundation
import ServiceManagement
import PadDialCore
import TrackpadBridge

private weak var listeningModel: AppModel?
// Called by the private framework thread. Copy scalar values before leaving the callback.
private func touchCallback(_ count: Int32, _ id: Int32, _ x: Float, _ y: Float) {
    DispatchQueue.main.async {
        listeningModel?.consume(count: Int(count), id: id, x: Double(x), y: Double(y))
    }
}

final class AppModel: ObservableObject {
    private static let storageKey = "PadDial.settings.v1"
    @Published var config: Configuration {
        didSet {
            if let data = try? JSONEncoder().encode(config) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
            if oldValue != config {
                recognizer.reset(waitForLift: contactDown)
                firedDiscrete = false
            }
            if oldValue.enabled != config.enabled { config.enabled ? start() : stop() }
        }
    }
    @Published private(set) var listening = false
    @Published private(set) var hasTouch = false
    @Published private(set) var status = "Starting…"
    @Published private(set) var lastAction = "No gestures yet"
    @Published private(set) var accessibility = false
    @Published private(set) var loginEnabled = false
    @Published private(set) var loginMessage = ""
    @Published private(set) var lastError = false
    var onStatusChange: (() -> Void)?
    private var recognizer = GestureRecognizer()
    private var firedDiscrete = false
    private var contactDown = false
    private let hud = GestureHUD()
    private var observerTokens: [NSObjectProtocol] = []

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(Configuration.self, from: data) {
            config = saved
        } else { config = Configuration() }
    }
    func launch() {
        listeningModel = self
        refreshPermissions()
        let center = NSWorkspace.shared.notificationCenter
        observerTokens.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.stop(reason: "Sleeping")
        })
        observerTokens.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.start()
        })
        start()
    }
    func shutdown() {
        stop()
        for token in observerTokens { NSWorkspace.shared.notificationCenter.removeObserver(token) }
        observerTokens.removeAll()
        listeningModel = nil
    }
    func start() {
        guard config.enabled else { stop(); return }
        guard !listening else { return }
        recognizer.reset()
        firedDiscrete = false; contactDown = false; hasTouch = false
        listening = pd_start(touchCallback) != 0
        status = listening ? "Waiting for trackpad touch" : String(cString: pd_last_error())
        onStatusChange?()
    }
    func stop(reason: String = "Gestures paused") {
        listening = false
        pd_stop()
        recognizer.reset()
        firedDiscrete = false; contactDown = false; hasTouch = false
        hud.hide()
        status = reason
        onStatusChange?()
    }
    func retry() { stop(reason: "Reconnecting…"); start(); refreshPermissions() }
    func consume(count: Int, id: Int32, x: Double, y: Double) {
        guard listening, config.enabled else { return }
        // Ignore clicks and drags; the private API is observational, not an event tap.
        if count > 0 && !hasTouch {
            hasTouch = true; status = "Trackpad connected"; onStatusChange?()
        }
        contactDown = count > 0
        if count == 0 { firedDiscrete = false }
        if count > 0 && NSEvent.pressedMouseButtons != 0 {
            recognizer.reset(waitForLift: true); return
        }
        let option = NSEvent.modifierFlags.contains(.option)
        let adjustedY = config.reverseY ? 1 - y : y
        guard let tick = recognizer.process(count: count, id: id, x: x, y: adjustedY,
                                            config: config, modifierHeld: option) else { return }
        let action = config.action(for: tick.slot)
        guard action != .none else { return }
        if !action.repeats {
            guard !firedDiscrete else { return }
            firedDiscrete = true
        }
        perform(action, steps: action.repeats ? tick.steps : 1, shortcut: config.shortcuts[tick.slot] ?? "")
    }
    func preview(_ slot: Slot) {
        let action = config.action(for: slot)
        guard action != .none else { return }
        perform(action, steps: 1, shortcut: config.shortcuts[slot] ?? "")
    }
    private func perform(_ action: Action, steps: Int, shortcut: String) {
        let result = SystemActions.execute(action, steps: steps, shortcut: shortcut)
        lastAction = result.message
        lastError = result.failed
        if config.feedback { hud.show(result: result, symbol: actionSymbol(action)) }
    }
    private func actionSymbol(_ action: Action) -> String {
        switch action {
        case .brightnessUp, .brightnessDown: return "sun.max.fill"
        case .volumeUp, .volumeDown, .mute: return "speaker.wave.2.fill"
        case .keyboardUp, .keyboardDown: return "light.max"
        case .nextTrack, .previousTrack, .playPause: return "music.note"
        default: return "command"
        }
    }
    func refreshPermissions() {
        accessibility = SystemActions.trusted
        let current = SMAppService.mainApp.status
        loginEnabled = current == .enabled
        loginMessage = current == .requiresApproval ? "Approve PadDial in Login Items." : ""
    }
    func requestAccessibility() {
        SystemActions.requestAccessibility()
        SystemActions.openAccessibility()
    }
    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            refreshPermissions()
        } catch {
            refreshPermissions()
            loginMessage = "Login item: " + error.localizedDescription
        }
    }
    func restore() { config = Configuration(); refreshPermissions() }
}
