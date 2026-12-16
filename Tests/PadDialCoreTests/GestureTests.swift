import XCTest
@testable import PadDialCore

final class GestureTests: XCTestCase {
    private let settings = Configuration()
    private func feed(_ engine: inout GestureRecognizer, _ x: Double, _ y: Double,
                      count: Int = 1, id: Int32 = 1) -> GestureTick? {
        engine.process(count: count, id: id, x: x, y: y, config: settings)
    }
    func testAllEightDirections() {
        let cases: [(Double, Double, Double, Double, Slot)] = [
            (0.04,0.45,0.04,0.60,.leftUp), (0.04,0.55,0.04,0.40,.leftDown),
            (0.96,0.45,0.96,0.60,.rightUp), (0.96,0.55,0.96,0.40,.rightDown),
            (0.45,0.96,0.30,0.96,.topLeft), (0.45,0.96,0.60,0.96,.topRight),
            (0.45,0.04,0.30,0.04,.bottomLeft), (0.45,0.04,0.60,0.04,.bottomRight)
        ]
        for (x1,y1,x2,y2,expected) in cases {
            var engine = GestureRecognizer()
            XCTAssertNil(feed(&engine,x1,y1))
            XCTAssertEqual(feed(&engine,x2,y2)?.slot, expected)
        }
    }
    func testCenterStartCannotArmAtEdge() {
        var engine = GestureRecognizer()
        XCTAssertNil(feed(&engine,0.5,0.5))
        XCTAssertNil(feed(&engine,0.96,0.5))
        XCTAssertNil(feed(&engine,0.96,0.7))
        XCTAssertNil(feed(&engine,0,0,count:0))
        XCTAssertNil(feed(&engine,0.96,0.5))
        XCTAssertEqual(feed(&engine,0.96,0.7)?.slot,.rightUp)
    }
    func testRejectCornersMultiTouchAndFingerSwap() {
        var engine = GestureRecognizer()
        XCTAssertNil(feed(&engine,0.02,0.02))
        XCTAssertNil(feed(&engine,0.02,0.4))
        _ = feed(&engine,0,0,count:0)
        _ = feed(&engine,0.96,0.4)
        XCTAssertNil(feed(&engine,0.96,0.5,count:2))
        XCTAssertNil(feed(&engine,0.96,0.7))
        _ = feed(&engine,0,0,count:0)
        _ = feed(&engine,0.96,0.4)
        XCTAssertNil(feed(&engine,0.96,0.7,id:2))
    }
    func testJitterAndReversal() {
        var engine = GestureRecognizer()
        _ = feed(&engine,0.96,0.5)
        XCTAssertNil(feed(&engine,0.96,0.51))
        XCTAssertEqual(feed(&engine,0.96,0.7)?.slot,.rightUp)
        XCTAssertNil(feed(&engine,0.96,0.7))
        XCTAssertEqual(feed(&engine,0.96,0.45)?.slot,.rightDown)
    }
    func testCrossAxisRejectsAndReset() {
        var engine = GestureRecognizer()
        _ = feed(&engine,0.96,0.4)
        XCTAssertNil(feed(&engine,0.82,0.45))
        XCTAssertNil(feed(&engine,0.96,0.7))
        engine.reset(waitForLift:true)
        XCTAssertNil(feed(&engine,0.96,0.6))
        _ = feed(&engine,0,0,count:0)
        _ = feed(&engine,0.96,0.4)
        XCTAssertEqual(feed(&engine,0.96,0.6)?.slot,.rightUp)
    }
    func testModifierMustBeHeldFromBeginning() {
        var engine = GestureRecognizer()
        var config = settings
        config.optionRequired = true
        XCTAssertNil(engine.process(count:1,id:1,x:0.96,y:0.4,config:config,modifierHeld:false))
        XCTAssertNil(engine.process(count:1,id:1,x:0.96,y:0.6,config:config,modifierHeld:true))
        _ = engine.process(count:0,id:1,x:0,y:0,config:config)
        _ = engine.process(count:1,id:1,x:0.96,y:0.4,config:config)
        XCTAssertEqual(engine.process(count:1,id:1,x:0.96,y:0.6,config:config)?.slot,.rightUp)
    }
    func testDisabledAndInvalidInput() {
        var config = settings
        config.enabled = false
        var engine = GestureRecognizer()
        XCTAssertNil(engine.process(count:1,id:1,x:0.96,y:0.4,config:config))
        XCTAssertNil(engine.process(count:1,id:1,x:0.96,y:0.6,config:config))
        engine.reset()
        XCTAssertNil(feed(&engine,Double.nan,0.5))
        XCTAssertNil(feed(&engine,0.96,0.7))
    }
    func testSettingsRoundTrip() throws {
        var config = settings
        config.mappings[.topRight] = .customShortcut
        config.shortcuts[.topRight] = "cmd+shift+k"
        let decoded = try JSONDecoder().decode(Configuration.self, from: JSONEncoder().encode(config))
        XCTAssertEqual(decoded,config)
        XCTAssertEqual(decoded.action(for:.leftUp),.brightnessUp)
        XCTAssertEqual(decoded.action(for:.rightDown),.volumeDown)
    }
    func testSensitivityIncreasesSteps() {
        var config = settings
        config.sensitivity = 1
        var engine = GestureRecognizer()
        _ = engine.process(count:1,id:1,x:0.96,y:0.4,config:config)
        let tick = engine.process(count:1,id:1,x:0.96,y:0.6,config:config)
        XCTAssertGreaterThan(tick?.steps ?? 0,4)
    }
}
