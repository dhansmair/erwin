import ErwinCore
import ErwinProtocol

/// Maps a decoded `Request` to a `Response`. `ping`, `status`, `configEdit` and `notice` are
/// answered here; everything else is forwarded to the main-actor `WindowManager`. A `notice` is
/// answered here so that it is posted while the manager refuses commands for want of the
/// permission.
package struct CommandRouter: Sendable {
  private let manager: WindowManager?
  /// The server's process facts; `status` fills in the tiling state from the manager.
  private let status: ServerStatus?
  /// Opening an editor is erwind's own: ErwinServer can't reach the platform code that does it.
  private let openConfig: (@MainActor @Sendable () -> Response)?

  /// `manager` is `nil` only in tests that exercise the socket layer alone; window commands
  /// then answer with an error.
  package init(
    manager: WindowManager? = nil, status: ServerStatus? = nil,
    openConfig: (@MainActor @Sendable () -> Response)? = nil
  ) {
    self.manager = manager
    self.status = status
    self.openConfig = openConfig
  }

  /// From a socket thread. `ping` is answered there, so it works while the main actor waits on
  /// an app that is slow to answer.
  package func handle(_ request: Request) async -> Response {
    if case .ping = request { return .pong }
    return await MainActor.run { respond(to: request) }
  }

  /// From the main actor, as the menu bar items send them.
  @MainActor
  package func respond(to request: Request) -> Response {
    switch request {
    case .ping:
      return .pong
    case .status:
      guard var status else { return .error("status is not available") }
      if let manager {
        status.tiling = manager.tilingStatus
        status.configChanges = manager.configChanges
        status.access = manager.access
        status.input = manager.inputListeners
      }
      return .status(status)
    case .configEdit:
      return openConfig?() ?? .error("opening the config file is not available")
    case .notice(let command, let error):
      guard let manager else { return .error("window management is not available") }
      return manager.notifyCommandFailed(command, error: error)
        ? .ok : .error("erwind can't post notifications: it doesn't run as Erwin.app")
    default:
      guard let manager else { return .error("window management is not available") }
      return manager.handle(request)
    }
  }
}
