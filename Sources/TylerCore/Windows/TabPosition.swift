/// Which tab of its native tab group a window shows: `index` counts from 0, left to right.
package struct TabPosition: Equatable, Sendable {
  package var index: Int
  package var count: Int

  package init(index: Int, count: Int) {
    self.index = index
    self.count = count
  }
}
