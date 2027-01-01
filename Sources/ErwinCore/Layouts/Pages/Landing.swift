/// How high each window is drawn, as shares of the page: where a window that moves sideways lands.
struct Landing {
  private var heights: [WindowID: Double] = [:]
  /// The middle of the window that moves.
  private var middle = 0.5

  init(of window: WindowID, on pages: [Page]) {
    for column in pages.flatMap(\.columns) {
      let total = column.rows.reduce(0) { $0 + $1.height }
      var above = 0.0
      for row in column.rows {
        let height = row.height / total
        heights[row.window] = height
        if row.window == window { middle = above + height / 2 }
        above += height
      }
    }
  }

  /// How many of `others`, the windows of a column, stay above it: as many as bring its middle
  /// nearest to where it was, with an equal share of the column. Of two places as near it is the
  /// outer one, and the upper one for a window from the middle.
  func place(among others: [WindowID]) -> Int {
    let all = others.reduce(0) { $0 + (heights[$1] ?? 0) }
    let count = Double(others.count)
    var above = 0.0
    var best = (place: 0, distance: Double.infinity)
    for place in 0...others.count {
      let top = others.isEmpty ? 0 : above * count / all
      let distance = abs(top + 0.5 - middle * (count + 1)) / (count + 1)
      let isAsNear = distance < best.distance + Self.tolerance
      if distance < best.distance - Self.tolerance || isAsNear && middle > 0.5 + Self.tolerance {
        best = (place, distance)
      }
      if place < others.count { above += heights[others[place]] ?? 0 }
    }
    return best.place
  }

  private static let tolerance = 1e-6
}
