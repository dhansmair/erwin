/// How the highlight goes to the current workspace's card when that changes: it glides along a
/// line, and anywhere else it hops, fading out at `leaving`, then in from `arriving`, so it never
/// crosses the cards between two lines.
package enum OverviewHighlightMove: Equatable, Sendable {
  case glide
  case hop(leaving: OverviewHighlight, arriving: OverviewHighlight)
}
