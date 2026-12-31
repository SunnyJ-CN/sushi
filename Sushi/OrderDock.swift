import UIKit

// Keep the chevrons small, but give each half of the counter a full-height tap target.
private func counter(_ item: Item, value: Int, change: @escaping (Int) -> Void) -> UIView {
  let name = label(item.name, 10)
  let number = label(String(value), 13)
  number.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
  for text in [name, number] {
    text.numberOfLines = 1
    text.textAlignment = .center
    text.adjustsFontSizeToFitWidth = true
    text.minimumScaleFactor = 0.7
    text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
  }
  let center = UIStackView(arrangedSubviews: [name, number])
  center.axis = .vertical
  center.isUserInteractionEnabled = false
  center.translatesAutoresizingMaskIntoConstraints = false
  var current = value
  func arrow(_ delta: Int) -> UIButton {
    let b = UIButton(type: .system)
    let icon = UIImage(
      systemName: delta < 0 ? "chevron.left" : "chevron.right",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .bold))
    b.setImage(icon, for: .normal)
    b.contentHorizontalAlignment = delta < 0 ? .leading : .trailing
    b.accessibilityLabel = (delta < 0 ? "减少" : "增加") + item.name
    b.addAction(
      UIAction { _ in
        current = max(0, current + delta)
        number.text = String(current)
        change(current)
      }, for: .touchUpInside)
    return b
  }
  let controls = row(arrow(-1), arrow(1))
  controls.alignment = .fill
  controls.spacing = 0
  controls.distribution = .fillEqually
  controls.addSubview(center)
  NSLayoutConstraint.activate([
    center.centerYAnchor.constraint(equalTo: controls.centerYAnchor),
    center.leadingAnchor.constraint(equalTo: controls.leadingAnchor, constant: 11),
    center.trailingAnchor.constraint(equalTo: controls.trailingAnchor, constant: -11),
  ])
  return controls
}

func supplyStrip(_ supplies: [Item], packs: Counts, change: @escaping (String, Int) -> Void)
  -> UIView
{
  let scroll = UIScrollView()
  scroll.showsHorizontalScrollIndicator = false
  scroll.delaysContentTouches = false
  let items = UIStackView()
  items.spacing = 12
  items.distribution = .fillEqually
  for item in supplies {
    items.addArrangedSubview(
      counter(item, value: packs[item.id, default: 0]) { change(item.id, $0) })
  }
  items.translatesAutoresizingMaskIntoConstraints = false
  scroll.addSubview(items)
  let guide = scroll.contentLayoutGuide
  let fit = items.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
  fit.priority = .defaultHigh
  NSLayoutConstraint.activate([
    scroll.heightAnchor.constraint(equalToConstant: 44),
    items.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
    items.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
    items.topAnchor.constraint(equalTo: guide.topAnchor),
    items.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
    items.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
    items.widthAnchor.constraint(greaterThanOrEqualToConstant: CGFloat(supplies.count * 74 - 12)),
    fit,
  ])
  return scroll
}
