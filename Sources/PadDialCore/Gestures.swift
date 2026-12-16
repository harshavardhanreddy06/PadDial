import Foundation

public enum Edge: String, CaseIterable, Codable, Identifiable {
    case left, right, top, bottom
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    public var slots: [Slot] {
        switch self {
        case .left: return [.leftUp, .leftDown]
        case .right: return [.rightUp, .rightDown]
        case .top: return [.topLeft, .topRight]
        case .bottom: return [.bottomLeft, .bottomRight]
        }
    }
}

public enum Slot: String, CaseIterable, Codable, Identifiable {
    case leftUp, leftDown, rightUp, rightDown, topLeft, topRight, bottomLeft, bottomRight
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .leftUp, .rightUp: return "Swipe up"
        case .leftDown, .rightDown: return "Swipe down"
        case .topLeft, .bottomLeft: return "Swipe left"
        case .topRight, .bottomRight: return "Swipe right"
        }
    }
    public var symbol: String {
        switch self {
        case .leftUp, .rightUp: return "arrow.up"
        case .leftDown, .rightDown: return "arrow.down"
        case .topLeft, .bottomLeft: return "arrow.left"
        case .topRight, .bottomRight: return "arrow.right"
        }
    }
}

public enum Action: String, CaseIterable, Codable, Identifiable {
    case none, volumeUp, volumeDown, brightnessUp, brightnessDown, mute
    case previousTrack, nextTrack, playPause, desktopLeft, desktopRight
    case keyboardUp, keyboardDown, missionControl, minimize, fullscreen
    case customShortcut
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .none: return "Disabled"
        case .volumeUp: return "Volume up"
        case .volumeDown: return "Volume down"
        case .brightnessUp: return "Brightness up"
        case .brightnessDown: return "Brightness down"
        case .mute: return "Toggle mute"
        case .previousTrack: return "Previous track"
        case .nextTrack: return "Next track"
        case .playPause: return "Play / pause"
        case .desktopLeft: return "Desktop left"
        case .desktopRight: return "Desktop right"
        case .keyboardUp: return "Keyboard light up"
        case .keyboardDown: return "Keyboard light down"
        case .missionControl: return "Mission Control"
        case .minimize: return "Minimize window"
        case .fullscreen: return "Toggle full screen"
        case .customShortcut: return "Custom shortcut"
        }
    }
    public var repeats: Bool {
        switch self {
        case .volumeUp, .volumeDown, .brightnessUp, .brightnessDown, .keyboardUp, .keyboardDown: return true
        default: return false
        }
    }
}

public struct Configuration: Codable, Equatable {
    public var enabled = true
    public var edgeWidth = 0.09
    public var sensitivity = 0.55
    public var optionRequired = false
    public var feedback = true
    public var reverseY = false
    public var mappings: [Slot: Action] = [
        .leftUp: .brightnessUp, .leftDown: .brightnessDown,
        .rightUp: .volumeUp, .rightDown: .volumeDown,
        .topLeft: .desktopLeft, .topRight: .desktopRight,
        .bottomLeft: .previousTrack, .bottomRight: .nextTrack
    ]
    public var shortcuts: [Slot: String] = [:]
    public init() {}
    public func action(for slot: Slot) -> Action { mappings[slot] ?? .none }
    public var safeWidth: Double { edgeWidth.isFinite ? min(0.18, max(0.04, edgeWidth)) : 0.09 }
    public var stepDistance: Double {
        let s = sensitivity.isFinite ? min(1, max(0, sensitivity)) : 0.55
        return 0.075 - 0.05 * s
    }
}

public struct GestureTick: Equatable {
    public let slot: Slot
    public let steps: Int
    public init(slot: Slot, steps: Int) { self.slot = slot; self.steps = steps }
}

/// Pure, hardware-independent recognizer. Coordinates are normalized, y grows upward.
/// Rejects corners, multi-touch, mid-pad starts, transverse movements and mid-contact rearming.
public struct GestureRecognizer {
    private enum Session {
        case idle, rejected
        case tracking(id: Int32, edge: Edge, startX: Double, startY: Double, anchor: Double)
    }
    private var session: Session = .idle
    public init() {}
    public mutating func reset(waitForLift: Bool = false) { session = waitForLift ? .rejected : .idle }

    public mutating func process(count: Int, id: Int32, x: Double, y: Double,
                                 config: Configuration, modifierHeld: Bool = true) -> GestureTick? {
        if count == 0 { reset(); return nil }
        guard count == 1, config.enabled, (!config.optionRequired || modifierHeld),
              x.isFinite, y.isFinite, x >= 0, x <= 1, y >= 0, y <= 1 else {
            session = .rejected; return nil
        }
        let width = config.safeWidth
        switch session {
        case .idle:
            var edges: [Edge] = []
            if x <= width { edges.append(.left) }
            if x >= 1 - width { edges.append(.right) }
            if y >= 1 - width { edges.append(.top) }
            if y <= width { edges.append(.bottom) }
            guard edges.count == 1, let edge = edges.first else {
                session = .rejected; return nil
            }
            let along = (edge == .left || edge == .right) ? y : x
            session = .tracking(id: id, edge: edge, startX: x, startY: y, anchor: along)
            return nil
        case .rejected: return nil
        case let .tracking(activeID, edge, startX, startY, anchor):
            guard activeID == id else { session = .rejected; return nil }
            let vertical = edge == .left || edge == .right
            let along = vertical ? y : x
            let transverse = vertical ? abs(x - startX) : abs(y - startY)
            let totalAlong = vertical ? abs(y - startY) : abs(x - startX)
            // A modest dead zone allows imperfect finger placement.
            guard transverse <= max(0.035, width * 0.8),
                  !(transverse > 0.035 && transverse > totalAlong * 0.8) else {
                session = .rejected; return nil
            }
            let delta = along - anchor
            let distance = config.stepDistance
            guard abs(delta) >= distance else { return nil }
            let rawSteps = Int(abs(delta) / distance)
            let steps = min(12, rawSteps)
            let positive = delta > 0
            let slot: Slot
            switch edge {
            case .left: slot = positive ? .leftUp : .leftDown
            case .right: slot = positive ? .rightUp : .rightDown
            case .top: slot = positive ? .topRight : .topLeft
            case .bottom: slot = positive ? .bottomRight : .bottomLeft
            }
            let nextAnchor = anchor + Double(rawSteps) * distance * (positive ? 1 : -1)
            session = .tracking(id: id, edge: edge, startX: startX, startY: startY, anchor: nextAnchor)
            return GestureTick(slot: slot, steps: steps)
        }
    }
}
