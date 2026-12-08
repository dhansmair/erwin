import ErwinCore
import Testing

@Suite struct NoticeGateTests {
  @Test func theFirstNoticeOfAKeyGoesOut() {
    var gate = NoticeGate()
    let admitted = gate.admits("config", at: .seconds(3))
    #expect(admitted)
  }

  @Test(arguments: [
    (Duration.seconds(0), false), (.seconds(9), false), (.seconds(10), true), (.seconds(60), true),
  ])
  func theSameKeyWaitsForTheQuiet(after delay: Duration, goesOut: Bool) {
    var gate = NoticeGate()
    _ = gate.admits("config", at: .seconds(5))
    let admitted = gate.admits("config", at: .seconds(5) + delay)
    #expect(admitted == goesOut)
  }

  @Test func otherKeysDontWait() {
    var gate = NoticeGate()
    _ = gate.admits("config", at: .zero)
    let admitted = gate.admits("command", at: .seconds(1))
    #expect(admitted)
  }

  @Test func aHeldBackNoticeDoesntStartTheQuietAgain() {
    var gate = NoticeGate()
    _ = gate.admits("config", at: .zero)
    _ = gate.admits("config", at: .seconds(8))
    let admitted = gate.admits("config", at: .seconds(10))
    #expect(admitted)
  }
}
