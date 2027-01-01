/// The windows on one side of another, as a layout knows them.
package enum WindowsBeside: Equatable, Sendable {
  /// The layout has no columns to go by: the frames say what is beside what.
  case asFramesLie
  /// The indices of the column there.
  case column(Range<Int>)
  case nothing
}
