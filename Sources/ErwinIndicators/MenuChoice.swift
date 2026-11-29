import ErwinProtocol

/// What choosing a menu item does: send a request, as `erwin` would, or quit erwind.
package enum MenuChoice: Equatable, Sendable {
  case request(Request)
  case quit
}
