import CoreGraphics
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

struct Stroke {
  var visited = Set<Int>()
  var adding = true
  mutating func apply(
    from a: CGPoint, to end: CGPoint, layout: Layout, total: Int, selected: inout Set<Int>
  ) {
    func visit(_ p: CGPoint) {
      guard let i = layout.index(p), i < total, visited.insert(i).inserted else { return }
      if visited.count == 1 { adding = !selected.contains(i) }
      if adding { selected.insert(i) } else { selected.remove(i) }
    }
    let dx = end.x - a.x
    let dy = end.y - a.y
    let steps = max(1, Int(ceil(hypot(dx, dy) / max(1, layout.unit / 4))))
    for j in 0...steps {
      let t = CGFloat(j) / CGFloat(steps)
      visit(CGPoint(x: a.x + dx * t, y: a.y + dy * t))
    }

  }
}
