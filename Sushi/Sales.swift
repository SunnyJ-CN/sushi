import UIKit

extension Stall {
  func run(_ shift: Shift) {
    let edit = editingSale
    let loads = shift.available(editing: edit)
    var sale = pendingOrder ?? shift.order(editing: edit)
    // Editing a past sale can use stock already selected for the pending customer.
    for load in loads where sale.pieces[load.id, default: 0] > load.count {
      sale.pieces[load.id] = load.count > 0 ? load.count : nil
    }
    pendingOrder = sale
    configureActions(shift, loads: loads)
    let waiting = shift.sales.filter { $0.pieces.isEmpty }.count
    let total = shift.sales.reduce(0) { $0 + $1.total }
    func metric(_ name: String, _ value: String, _ tint: UIColor = green) -> UIView {
      let amount = label(value, 21, tint)
      amount.numberOfLines = 1
      amount.adjustsFontSizeToFitWidth = true
      let column = UIStackView(arrangedSubviews: [
        label(name, 11, green.withAlphaComponent(0.75)), amount,
      ])
      column.axis = .vertical
      column.spacing = 3
      return column
    }
    let stats = row(
      metric("已记金额", money(total), coral), metric("客数", "\(shift.guests)"),
      metric("待补口味", "\(waiting) 单"))
    stats.distribution = .fillProportionally
    stats.spacing = 20
    let info = label(
      [shift.place, shift.start.formatted(date: .omitted, time: .shortened) + " 开摊"]
        .filter { !$0.isEmpty }.joined(separator: "  ·  "), 12, green.withAlphaComponent(0.7))
    info.numberOfLines = 1
    add(card(stats, info))

    let tray = Tray(loads, selectable: true)
    var cursor = 0
    for l in loads {
      let n = sale.pieces[l.id] ?? 0
      tray.selected.formUnion(cursor..<(cursor + n))
      cursor += l.count
    }
    let hint = label("单指划选 · 双指滚动", 12)
    hint.textAlignment = .right
    add(row(label("寿司木盒", 18), hint), tray)
    if waiting > 0 { add(label("木盒余量尚未扣除待补订单", 12, coral)) }

    let submit = button("", true) { [weak self] in
      guard let self, let order = pendingOrder else { return }
      var next = shift
      next.record(order, editing: edit)
      if write({ $0.active = next }) { resetOrder() }
    }
    func update(_ order: Sale) {
      let action = edit == nil ? "记一客" : "保存修改"
      let details = order.quantity == 0 ? "" : "     \(order.quantity) 个    \(money(order.total))"
      submit.configuration?.title = action + details
    }
    tray.changed = { [weak self] counts in
      self?.pendingOrder?.pieces = counts
      if let current = self?.pendingOrder { update(current) }
    }
    update(sale)
    dock.addArrangedSubview(submit)
    if !shift.supplies.isEmpty {
      dock.addArrangedSubview(
        supplyStrip(shift.supplies, packs: sale.packs) { [weak self] id, count in
          self?.pendingOrder?.packs[id] = count
        })
    }
    guard edit == nil else { return }
    let count = label("\(shift.sales.count) 单", 13, green.withAlphaComponent(0.75))
    count.textAlignment = .right
    add(row(label("本场流水", 18), count))
    if shift.sales.isEmpty {
      let empty = label("记下第一客后，流水会显示在这里", 13, green.withAlphaComponent(0.7))
      empty.textAlignment = .center
      add(card(empty))
    } else {
      add(
        ledger(shift) { [weak self] index in
          guard let self else { return }
          suspendedOrder = pendingOrder
          pendingOrder = nil
          editingSale = index
          refresh()
          scroll.contentOffset = .zero
        })
    }
  }
  private func resetOrder() {
    pendingOrder = suspendedOrder
    suspendedOrder = nil
    editingSale = nil
    refresh()
    scroll.contentOffset = .zero
  }

  private func configureActions(_ shift: Shift, loads: [Load]) {
    let adjust = UIAction(title: "本单调价", image: UIImage(systemName: "tag")) { [weak self] _ in
      guard let self, let order = pendingOrder else { return }
      let page = OrderPrices()
      page.loads = loads.filter { $0.count > 0 }
      page.prices = order.prices
      page.apply = { [weak self] in self?.pendingOrder?.prices = $0 }
      push(page, "本单调价")
    }
    if editingSale != nil {
      title = "修改流水"
      navigationItem.rightBarButtonItems = [
        UIBarButtonItem(
          title: "取消修改", primaryAction: UIAction { [weak self] _ in self?.resetOrder() }),
        UIBarButtonItem(image: UIImage(systemName: "tag"), primaryAction: adjust),
      ]
      return
    }
    var actions = [
      adjust,
      UIAction(title: "中途补货", image: UIImage(systemName: "shippingbox")) {
        [weak self] _ in
        let p = Refill()
        p.shift = shift
        self?.push(p, "中途补货")
      },
    ]
    if !shift.sales.isEmpty {
      actions.append(
        UIAction(
          title: "撤销上一单", image: UIImage(systemName: "arrow.uturn.backward"),
          attributes: .destructive
        ) { [weak self] _ in
          self?.alert("撤销上一单并退回耗材？") { [weak self] in
            if self?.write({ $0.active?.sales.removeLast() }) == true { self?.refresh() }
          }
        })
    }
    let more = UIBarButtonItem(
      image: UIImage(systemName: "ellipsis.circle"), menu: UIMenu(children: actions))
    more.accessibilityLabel = "更多"
    var style = UIButton.Configuration.filled()
    style.title = "收摊"
    style.cornerStyle = .capsule
    style.baseBackgroundColor = UIColor(red: 0.99, green: 0.84, blue: 0.52, alpha: 1)
    style.baseForegroundColor = UIColor(red: 0.32, green: 0.21, blue: 0.09, alpha: 1)
    style.contentInsets = .init(top: 7, leading: 15, bottom: 7, trailing: 15)
    let close = UIButton(
      configuration: style,
      primaryAction: UIAction { [weak self] _ in
        guard let self else { return }
        if pendingOrder?.pieces.isEmpty == false {
          alert("本单还没记入流水，继续收摊将不计入这单的明细。") { [weak self] in self?.closeShift(shift) }
        } else {
          closeShift(shift)
        }
      })
    navigationItem.rightBarButtonItems = [UIBarButtonItem(customView: close), more]
  }

  private func closeShift(_ shift: Shift) {
    let p = Closing()
    p.shift = shift
    push(p, "收摊核对")
  }
}

private final class OrderPrices: Page {
  var loads: [Load] = []
  var prices: Counts = [:]
  var apply: ((Counts) -> Void)?
  override func drawPage() {
    if loads.isEmpty { return add(label("木盒里已经没有寿司了")) }
    for load in loads {
      add(
        card(
          label(load.name + "   ·   余 \(load.count) 个", 17),
          priceBar(prices[load.id] ?? load.price, maximum: load.price) { [weak self] in
            self?.prices[load.id] = $0
          }))
    }
    dock.addArrangedSubview(
      button("仅应用到本单", true) { [weak self] in
        guard let self else { return }
        apply?(prices)
        back()
      })
  }
}

// MARK: - 本单耗材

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

private func supplyStrip(_ supplies: [Item], packs: Counts, change: @escaping (String, Int) -> Void)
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

// MARK: - 本场流水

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

private func ledger(_ shift: Shift, edit: @escaping (Int) -> Void) -> UIView {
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
