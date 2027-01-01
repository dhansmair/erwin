import Testing

@testable import ErwinCore

/// What holds for every step, over random pages that are the same in every run.
@Suite("Workspace: the rules of steps on pages")
struct WorkspaceStepRulesTests {
  private static let limits = [1, 2, 3].flatMap { rows in
    [(1, 2), (2, 2), (1, 3), (2, 3), (3, 3)].map {
      PageLimits(rows: rows, columns: $0.1, minColumns: $0.0)
    }
  }
  private static let steps: [LayoutStep] =
    [.grow, .shrink] + Side.allCases.flatMap { [.move($0), .swap($0)] }

  /// Pages that opening windows and some steps lead to.
  private func check(limits: PageLimits, _ body: (Workspace) -> Void) {
    var generator = ParkMiller(state: UInt64(limits.rows * 10 + limits.columns))
    for _ in 0..<60 {
      var workspace = Workspace(layout: .pages)
      workspace.setPageLimits(limits)
      for window in windowIDs(count: Int.random(in: 1...8, using: &generator)) {
        workspace.insert(window)
        workspace.setFocus(window)
      }
      for _ in 0..<5 {
        if let step = Self.steps.randomElement(using: &generator) { workspace.take(step) }
        if let window = workspace.windows.randomElement(using: &generator) {
          workspace.setFocus(window)
        }
        body(workspace)
      }
    }
  }

  @Test(arguments: limits)
  func aStepKeepsTheWindowsAndThePagesInShape(limits: PageLimits) {
    check(limits: limits) { workspace in
      for step in Self.steps {
        var after = workspace
        let outcome = after.take(step)
        let change = "\(step): \(workspace.drawing) to \(after.drawing)"
        #expect((outcome == .changed) == (after.drawing != workspace.drawing), "\(change)")
        #expect(Set(after.windows) == Set(workspace.windows), "\(change)")
        #expect(after.focused == workspace.focused, "\(change)")
        for page in after.drawnPages {
          #expect(page.count <= limits.columns)
          #expect(page.count >= limits.fewestColumns(for: page.joined().count), "\(change)")
        }
      }
    }
  }

  /// There and back in any order of the two, as long as each step there did something.
  @Test(arguments: limits)
  func theOppositeStepsLeadBack(limits: PageLimits) {
    let orders = ["ab", "aabb", "abab", "aababb", "aaabbb"]
    check(limits: limits) { workspace in
      for step in Self.steps {
        for order in orders {
          var after = workspace
          let outcomes = order.map { after.take($0 == "a" ? step : step.opposite) }
          guard outcomes.allSatisfy({ $0 == .changed }) else { continue }
          #expect(after.windows == workspace.windows, "\(step) \(order): \(workspace.drawing)")
          #expect(after.pagesShape == workspace.pagesShape, "\(step) \(order)")
        }
      }
    }
  }

  @Test(arguments: limits)
  func growAndShrinkKeepTheOrderOfTheWindows(limits: PageLimits) {
    check(limits: limits) { workspace in
      for step in [LayoutStep.grow, .shrink] {
        var after = workspace
        after.take(step)
        #expect(after.windows == workspace.windows, "\(step): \(workspace.drawing)")
      }
    }
  }

  @Test(arguments: limits)
  func aMoveOrSwapSendsNoOtherWindowToAnotherPage(limits: PageLimits) {
    check(limits: limits) { workspace in
      for step in Self.steps where step != .grow && step != .shrink {
        var after = workspace
        after.take(step)
        #expect(
          Self.others(after) == Self.others(workspace),
          "\(step): \(workspace.drawing) to \(after.drawing)")
      }
    }
  }

  /// The windows on each page, without the one in use.
  private static func others(_ workspace: Workspace) -> Set<Set<WindowID>> {
    Set(
      workspace.drawnPages.map {
        Set($0.joined()).subtracting([workspace.focused].compactMap(\.self))
      }
    ).subtracting([[]])
  }
}
