import UIKit

struct Layout {
  let width: CGFloat
  static let gap: CGFloat = 0.12
  var unit: CGFloat { (width - 12) / (10 + 9 * Self.gap) }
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
final class Tray: UIView, UIGestureRecognizerDelegate {
  var loads: [Load] = []
  var selected = Set<Int>()
  var images = [String: UIImage]()
  var changed: ((Counts) -> Void)?
  var total: Int { loads.reduce(0) { $0 + $1.count } }
  var layout: Layout { Layout(width: bounds.width) }
  override var intrinsicContentSize: CGSize {
    CGSize(width: UIView.noIntrinsicMetric, height: layout.height(total))
  }
  private var last: CGPoint?
  private var visited = Set<Int>()
  private var adding = true
  private var width: CGFloat = 0
  init(_ loads: [Load], selectable: Bool = false) {
    super.init(frame: .zero)
    self.loads = loads
    loadImages()
    backgroundColor = UIColor(red: 0.94, green: 0.78, blue: 0.55, alpha: 1)
    layer.cornerRadius = 9
    clipsToBounds = true
    layer.borderWidth = 3
    layer.borderColor = UIColor.brown.withAlphaComponent(0.65).cgColor
    contentMode = .redraw
    if selectable {
      let pan = UIPanGestureRecognizer(target: self, action: #selector(drag))
      pan.maximumNumberOfTouches = 1
      pan.delegate = self
      addGestureRecognizer(pan)
      addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
    }
  }
  required init?(coder: NSCoder) { fatalError() }
  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool { otherGestureRecognizer.view is UIScrollView }
  override func layoutSubviews() {
    super.layoutSubviews()
    if width != bounds.width {
      width = bounds.width
      invalidateIntrinsicContentSize()
    }
  }
  func clear() {
    selected.removeAll()
    notify()
  }
  func notify() {
    var counts = Counts()
    for i in selected { if let l = load(at: i) { counts[l.id, default: 0] += 1 } }
    changed?(counts)
    setNeedsDisplay()
  }
  func load(at index: Int) -> Load? {
    var offset = index
    for l in loads {
      if offset < l.count { return l }
      offset -= l.count
    }
    return nil
  }
  func visit(_ p: CGPoint) {
    guard let i = layout.index(p), i < total, visited.insert(i).inserted else { return }
    if visited.count == 1 { adding = !selected.contains(i) }
    if adding { selected.insert(i) } else { selected.remove(i) }
  }
  @objc func tap(_ g: UITapGestureRecognizer) {
    visited.removeAll()
    visit(g.location(in: self))
    notify()
  }
  @objc func drag(_ g: UIPanGestureRecognizer) {
    let end = g.location(in: self)
    if g.state == .began {
      visited.removeAll()
      let d = g.translation(in: self)
      last = CGPoint(x: end.x - d.x, y: end.y - d.y)
    }
    let a = last ?? end
    let dx = end.x - a.x
    let dy = end.y - a.y
    let steps = max(1, Int(ceil(hypot(dx, dy) / max(1, layout.unit / 4))))
    for j in 0...steps {
      let t = CGFloat(j) / CGFloat(steps)
      visit(CGPoint(x: a.x + dx * t, y: a.y + dy * t))
    }
    last = end
    notify()
  }
  override func draw(_ dirty: CGRect) {
    let m = layout
    guard m.unit > 0 else { return }
    UIColor.brown.withAlphaComponent(0.14).setStroke()
    for y in stride(from: 0, to: bounds.height, by: 9) {
      let p = UIBezierPath()
      p.move(to: CGPoint(x: 0, y: y))
      p.addQuadCurve(
        to: CGPoint(x: bounds.width, y: y + 2),
        controlPoint: CGPoint(x: bounds.midX, y: y + 6 * sin(y)))
      p.stroke()
    }
    for i in 0..<total {
      let r = m.rect(i)
      guard dirty.intersects(r), let l = load(at: i) else { continue }
      if let image = images[l.id] { image.draw(in: r) } else { Self.paint(l.name, r) }
      if selected.contains(i) {
        coral.setStroke()
        let path = UIBezierPath(roundedRect: r, cornerRadius: r.width / 2)
        path.lineWidth = 3
        path.stroke()
        let dot = CGRect(x: r.midX - 9, y: r.midY - 9, width: 18, height: 18)
        coral.setFill()
        UIBezierPath(ovalIn: dot).fill()
        UIImage(systemName: "checkmark")?.withTintColor(.white, renderingMode: .alwaysOriginal)
          .draw(in: dot.insetBy(dx: 3, dy: 3))
      }
    }
  }
  static func paint(_ name: String, _ r: CGRect) {
    let seed = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
    let hue: CGFloat =
      name.contains("肉松")
      ? 0.082
      : name.contains("三文鱼")
        ? 0.04 : name.contains("玉米") ? 0.125 : name.contains("蟹") ? 0.99 : CGFloat(seed % 100) / 100
    for j in 0...2 {
      let b = r.insetBy(dx: CGFloat(j) * r.width * 0.065, dy: CGFloat(j) * r.width * 0.065)
      [
        UIColor(red: 0.13, green: 0.2, blue: 0.16, alpha: 1), paper,
        UIColor(hue: hue, saturation: 0.64, brightness: 0.94, alpha: 1),
      ][j].setFill()
      UIBezierPath(roundedRect: b, cornerRadius: b.width / 2).fill()
    }
    for k in 0..<15 {
      let x = CGFloat((k * 7 + seed) % 13) / 13
      let y = CGFloat(k) / 15
      (k % 3 == 0 ? green : paper).withAlphaComponent(0.72).setFill()
      UIBezierPath(
        ovalIn: CGRect(
          x: r.minX + r.width * (0.23 + x * 0.45), y: r.minY + r.height * (0.19 + y * 0.57),
          width: r.width * 0.13, height: r.width * 0.1)
      ).fill()
    }
  }
}
