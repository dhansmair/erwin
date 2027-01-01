import Testing

@testable import ErwinCore

/// What holds on pages whatever is opened, closed and focused, over random sequences that are the
/// same in every run.
@Suite("Pages: random sequences")
struct PagesLayoutStateRandomTests {
  /// The generator of Park and Miller.
  private struct Generator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
      (0..<3).reduce(0) { bits, _ in
        state = state * 16807 % 2_147_483_647
        return bits << 22 ^ state
      }
    }
  }

  private static let limits = [1, 2, 3].flatMap { rows in
    [2, 3].map { PageLimits(rows: rows, columns: $0) }
  }

  @Test(arguments: limits)
  func theRulesHold(limits: PageLimits) {
    var generator = Generator(state: UInt64(limits.rows * 10 + limits.columns))
    for _ in 0..<80 {
      var sketch = PagesSketch(opening: Int.random(in: 0...6, using: &generator), limits: limits)
      for _ in 0..<14 {
        step(&sketch, using: &generator)
        checkPages(of: sketch, limits: limits)
        checkOpening(on: sketch, limits: limits)
        checkClosing(on: sketch, limits: limits)
      }
    }
  }

  private func step(_ sketch: inout PagesSketch, using generator: inout Generator) {
    let window = sketch.windows.randomElement(using: &generator)
    switch Int.random(in: 0..<6, using: &generator) {
    case 0, 1: sketch.open()
    case 2: sketch.close()
    case 3:
      guard let other = sketch.windows.randomElement(using: &generator), let window else { return }
      sketch.swap(window, other)
    default: if let window { sketch.focus(window) }
    }
  }

  private func checkPages(of sketch: PagesSketch, limits: PageLimits) {
    #expect(sketch.pages.flatMap(\.self).flatMap(\.self) == sketch.windows)
    for page in sketch.pages {
      #expect(page.count <= limits.columns, "\(sketch.picture)")
      #expect(page.count >= min(2, page.joined().count), "\(sketch.picture)")
      #expect(!page.isEmpty && page.allSatisfy { !$0.isEmpty }, "\(sketch.picture)")
    }
  }

  private func checkOpening(on sketch: PagesSketch, limits: PageLimits) {
    var opened = sketch
    opened.open()
    let change = "\(sketch.picture) to \(opened.picture)"
    #expect(Self.sharing(opened, of: sketch.windows) == Self.sharing(sketch), "\(change)")
    #expect(opened.windows.filter(sketch.windows.contains) == sketch.windows, "\(change)")
    #expect(Self.highest(opened) <= max(limits.rows, Self.highest(sketch)), "\(change)")
    if let old = Self.page(of: sketch.focused, in: sketch) {
      let isAlone = Self.page(of: opened.focused, in: opened)?.joined().count == 1
      #expect(isAlone == (old.joined().count >= limits.rows * limits.columns), "\(change)")
    }
    opened.close()
    #expect(opened.state.shape == sketch.state.shape, "\(change) to \(opened.picture)")
    #expect(opened.windows == sketch.windows)
  }

  private func checkClosing(on sketch: PagesSketch, limits: PageLimits) {
    guard let window = sketch.focused, let page = Self.page(of: window, in: sketch) else { return }
    var closed = sketch
    closed.close()
    let change = "\(sketch.picture) to \(closed.picture)"
    #expect(closed.windows == sketch.windows.filter { $0 != window }, "\(change)")
    #expect(Self.sharing(closed) == Self.sharing(sketch, of: closed.windows), "\(change)")
    let others = page.map { $0.filter { $0 != window } }.filter { !$0.isEmpty }
    guard let first = others.first?.first, others.count >= min(2, others.joined().count)
    else { return }
    // Without the pages as they were before a window opened, which other limits forget.
    closed = sketch
    closed.setLimits(PageLimits(rows: limits.rows + 1, columns: limits.columns))
    closed.setLimits(limits)
    closed.close()
    #expect(Self.page(of: first, in: closed) == others, "\(change)")
  }

  /// The windows of each page, `windows` only.
  private static func sharing(
    _ sketch: PagesSketch, of windows: [WindowID]? = nil
  ) -> [[WindowID]] {
    let windows = windows ?? sketch.windows
    return sketch.pages.map { $0.joined().filter(windows.contains) }.filter { !$0.isEmpty }
  }

  private static func highest(_ sketch: PagesSketch) -> Int {
    sketch.pages.joined().map(\.count).max() ?? 0
  }

  private static func page(of window: WindowID?, in sketch: PagesSketch) -> [[WindowID]]? {
    sketch.pages.first { page in page.contains { column in window.map(column.contains) == true } }
  }
}
