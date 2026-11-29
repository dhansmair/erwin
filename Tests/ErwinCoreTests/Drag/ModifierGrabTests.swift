import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("ModifierGrab")
struct ModifierGrabTests {
  private let grab = ModifierGrab(
    kind: .move, start: CGPoint(x: 300, y: 200),
    frame: CGRect(x: 100, y: 50, width: 400, height: 300), edges: [], isFloated: false)

  @Test(arguments: [
    (CGPoint(x: 300, y: 200), CGRect(x: 100, y: 50, width: 400, height: 300)),
    (CGPoint(x: 450, y: 180), CGRect(x: 250, y: 30, width: 400, height: 300)),
    (CGPoint(x: -100, y: 900), CGRect(x: -300, y: 750, width: 400, height: 300)),
  ])
  func aMoveTakesTheWindowAsFarAsThePointerWent(location: CGPoint, frame: CGRect) {
    #expect(grab.frame(movedTo: location) == frame)
  }
}
