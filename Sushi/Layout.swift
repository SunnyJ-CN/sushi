import Foundation

struct Layout {
  let width: CGFloat
  static let gap: CGFloat = 0.12
  var unit: CGFloat { max(0, width - 12) / (10 + 9 * Self.gap) }
  var pitch: CGFloat { unit * (1 + Self.gap) }
  var vertical: CGFloat { unit * (1.8 + Self.gap) }
  func height(_ n: Int) -> CGFloat {
    12 + CGFloat(max(1, (n + 9) / 10)) * vertical - unit * Self.gap
  }
  func rect(_ i: Int) -> CGRect {
    CGRect(
      x: 6 + CGFloat(i % 10) * pitch, y: 6 + CGFloat(i / 10) * vertical, width: unit,
      height: unit * 1.8)
  }
  func index(_ p: CGPoint) -> Int? {
    guard unit > 0 else { return nil }
    let col = Int(floor((p.x - 6 + unit * 0.06) / pitch))
    let r = Int(floor((p.y - 6 + unit * 0.06) / vertical))
    guard (0..<10).contains(col), r >= 0 else { return nil }
    return r * 10 + col
  }
}
