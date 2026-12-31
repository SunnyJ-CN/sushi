import UIKit

// Truncate only between flavors, so a sticker never loses its quantity.
private final class FlavorLine: UILabel {
  var groups: [NSAttributedString] = []
  private var lastWidth: CGFloat = -1

  override func layoutSubviews() {
    if bounds.width != lastWidth {
      lastWidth = bounds.width
      let line = NSMutableAttributedString()
      let dots = NSAttributedString(string: "…", attributes: [.font: font!])
      var width: CGFloat = 0
      for (index, group) in groups.enumerated() {
        let reserve = index == groups.count - 1 ? 0 : ceil(dots.size().width)
        width += ceil(group.size().width)
        if width + reserve > bounds.width {
          line.append(dots)
          break
        }
        line.append(group)
      }
      attributedText = line
    }
    super.layoutSubviews()
  }
}

private final class Receipt: UIControl {
  override var isHighlighted: Bool {
    didSet { backgroundColor = isHighlighted ? green.withAlphaComponent(0.06) : .clear }
  }

  init(
    sale: Sale, time: String, loads: [Load], pictures: [String: UIImage], edit: @escaping () -> Void
  ) {
    super.init(frame: .zero)
    let clock = label(time, 13, green.withAlphaComponent(0.75))
    clock.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    let pending = sale.pieces.isEmpty
    let amount = label(
      pending ? "—" : money(sale.total), 16, pending ? green.withAlphaComponent(0.5) : green)
    amount.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold)
    let count = label(pending ? "待补口味" : "\(sale.quantity) 个", 12, pending ? coral : green)
    let flavors = FlavorLine()
    flavors.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
    flavors.textColor = green
    flavors.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
    flavors.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    var names: [String] = []
    for load in loads {
      guard let n = sale.pieces[load.id], n > 0 else { continue }
      names.append("\(load.name) \(n) 个")
      let group = NSMutableAttributedString()
      if let image = pictures[load.id] {
        let sticker = NSTextAttachment()
        sticker.image = image
        sticker.bounds = CGRect(x: 0, y: -8, width: 28, height: 28)
        group.append(NSAttributedString(attachment: sticker))
      } else {
        group.append(NSAttributedString(string: load.name, attributes: [.font: flavors.font!]))
      }
      group.append(NSAttributedString(string: "×\(n)  ", attributes: [.font: flavors.font!]))
      flavors.groups.append(group)
    }
    for field in [clock, count, amount] {
      field.numberOfLines = 1
      field.setContentCompressionResistancePriority(.required, for: .horizontal)
    }
    let content = row(clock, count, flavors, amount)
    content.isUserInteractionEnabled = false
    content.translatesAutoresizingMaskIntoConstraints = false
    addSubview(content)
    NSLayoutConstraint.activate([
      heightAnchor.constraint(equalToConstant: 52),
      content.leadingAnchor.constraint(equalTo: leadingAnchor),
      content.trailingAnchor.constraint(equalTo: trailingAnchor),
      content.centerYAnchor.constraint(equalTo: centerYAnchor),
      flavors.heightAnchor.constraint(equalToConstant: 36),
    ])
    isAccessibilityElement = true
    accessibilityTraits = .button
    accessibilityLabel =
      ([time, count.text ?? ""] + names + [pending ? "金额待补" : money(sale.total)]).joined(
        separator: "，")
    accessibilityHint = "修改这笔流水"
    addAction(UIAction { _ in edit() }, for: .touchUpInside)
  }
  required init?(coder: NSCoder) { fatalError() }
}

func ledger(_ shift: Shift, edit: @escaping (Int) -> Void) -> UIView {
  let sheet = card()
  sheet.spacing = 0
  sheet.layoutMargins = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
  let clock = DateFormatter()
  clock.locale = Locale(identifier: "en_US_POSIX")
  clock.dateFormat = "HH:mm"
  var pictures: [String: UIImage] = [:]
  for load in shift.loads {
    let original = Artwork.sticker.image(load.id, name: load.name)
    pictures[load.id] = original?.preparingThumbnail(of: CGSize(width: 84, height: 84)) ?? original
  }
  for index in shift.sales.indices.reversed() {
    if index != shift.sales.count - 1 {
      let rule = UIView()
      rule.backgroundColor = green.withAlphaComponent(0.1)
      rule.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
      sheet.addArrangedSubview(rule)
    }
    let sale = shift.sales[index]
    sheet.addArrangedSubview(
      Receipt(
        sale: sale, time: clock.string(from: sale.time),
        loads: shift.loads, pictures: pictures
      ) { edit(index) })
  }
  return sheet
}
