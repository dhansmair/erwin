import Testing

@testable import ErwinCore

/// A window sent to another workspace and moved back takes the place it left from, as if it had
/// left a placeholder there, whatever changed meanwhile.
@Suite("Workspace: a window moved back")
struct WorkspaceReturnTests {
  /// Sends `windows` away from `workspace`, one after the other.
  private func send(_ windows: UInt32..., from workspace: inout Workspace) {
    for value in windows { workspace.sendAway(WindowID(value)) }
  }

  /// Moves `windows` back to `workspace` from a workspace elsewhere, one after the other.
  private func bring(_ windows: UInt32..., to workspace: inout Workspace) {
    for value in windows {
      workspace.receive(WindowID(value), from: makeWorkspace(value))
    }
  }

  @Test func itComesBackToItsPlaceNotAfterTheFocusedWindow() {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    send(2, from: &workspace)
    #expect(workspace.focused == WindowID(3))
    bring(2, to: &workspace)
    #expect(workspace.windows == ids(1, 2, 3))
    #expect(workspace.focused == WindowID(2))
  }

  @Test func backAndForthKeepsItsPlace() {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    for _ in 1...3 {
      send(2, from: &workspace)
      bring(2, to: &workspace)
    }
    #expect(workspace.windows == ids(1, 2, 3))
  }

  @Test func theMainWindowComesBackAsTheMainWindowInTall() {
    var workspace = makeWorkspace(1, 2, 3, focus: 1)
    send(1, from: &workspace)
    bring(1, to: &workspace)
    #expect(workspace.windows == ids(1, 2, 3))
  }

  @Test(arguments: [[2, 3], [3, 2]])
  func twoWindowsAwayComeBackInEitherOrder(returning order: [UInt32]) {
    var workspace = makeWorkspace(1, 2, 3, 4)
    send(2, 3, from: &workspace)
    for value in order { bring(value, to: &workspace) }
    #expect(workspace.windows == ids(1, 2, 3, 4))
  }

  @Test func aWindowWhoseNeighboursLeftTooStillFindsItsPlace() {
    var workspace = makeWorkspace(1, 2, 3)
    send(2, 1, from: &workspace)
    bring(2, to: &workspace)
    #expect(workspace.windows == ids(2, 3))
    bring(1, to: &workspace)
    #expect(workspace.windows == ids(1, 2, 3))
  }

  @Test func aWindowThatJoinedMeanwhileKeepsItsOwnPlace() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    send(2, from: &workspace)
    workspace.insert(WindowID(5))
    bring(2, to: &workspace)
    #expect(workspace.windows == ids(1, 2, 3, 5))
  }

  @Test func theWindowsThereNowKeepTheirOrder() {
    var workspace = makeWorkspace(1, 2, 3, 4)
    send(2, from: &workspace)
    workspace.swapSlots(0, 2)
    bring(2, to: &workspace)
    #expect(workspace.windows == ids(4, 3, 1, 2), "back after 1, the window it came after")
  }

  @Test func aLayoutChangeKeepsThePlace() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    send(2, from: &workspace)
    workspace.layout = .grid
    workspace.layout = .hstack
    bring(2, to: &workspace)
    #expect(workspace.windows == ids(1, 2, 3))
  }

  @Test func aWindowThatNeverLeftGoesInAfterTheFocusedOne() {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    send(3, from: &workspace)
    bring(9, to: &workspace)
    #expect(workspace.windows == ids(1, 2, 9))
  }

  @Test func aClosedWindowIsForgotten() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    send(2, from: &workspace)
    workspace.forgetDepartures(keepingOnly: Set(ids(1, 3)))
    bring(2, to: &workspace)
    #expect(workspace.windows == ids(1, 3, 2), "a new window with the old id goes in as new")
  }

  @Test func aFloatingWindowSentAwayLeavesNoPlace() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    workspace.float(WindowID(2))
    send(2, from: &workspace)
    bring(2, to: &workspace)
    #expect(workspace.windows == ids(1, 3, 2))
  }
}
