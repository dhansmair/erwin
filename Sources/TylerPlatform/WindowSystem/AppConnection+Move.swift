import ApplicationServices
import TylerCore
import TylerRuntime

extension AppConnection {
  /// A window and the writes that take it where it goes. An `AXUIElement` is an immutable handle
  /// on an element of another process, and the Accessibility API may be called from any thread.
  struct Move: @unchecked Sendable {
    let element: AXUIElement
    let writes: [FrameWrite]
  }

  /// Writes the steps of a move, on the app's own queue.
  nonisolated static func write(_ move: Move, of windowID: WindowID, through bridge: AXBridge) {
    for write in move.writes {
      let status = bridge.write(write, to: move.element)
      if status != .success {
        // One missed frame is invisible; the final placement reports real failures.
        stepLog.debug("window stepping failed - #\(windowID) - AX error \(status.rawValue)")
        return
      }
    }
  }

  nonisolated private static let stepLog = TylerLog(category: "ax")
}
