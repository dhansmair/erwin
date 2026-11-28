import CoreGraphics

extension CGRect {
  /// How the log writes a frame: `x,y widthxheight`, in whole points.
  var logDescription: String { "\(Int(minX)),\(Int(minY)) \(Int(width))x\(Int(height))" }
}
