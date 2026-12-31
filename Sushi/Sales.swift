import UIKit

extension Stall {
  func run(_ shift: Shift) {
    let loads = shift.available(editing: nil)
    let sale = pendingOrder ?? shift.order(editing: nil)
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
      shift.openingInfo(pending: locating(shift.id)), 12, green.withAlphaComponent(0.7))
    openingLabel = info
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
      guard book.active?.id == shift.id else { return }
      if write({ $0.active?.record(order, editing: nil) }) {
        pendingOrder = nil
        refresh()
        scroll.contentOffset = .zero
      }
    }
    func update(_ order: Sale) {
      let details = order.quantity == 0 ? "" : "     \(order.quantity) 个    \(money(order.total))"
      submit.configuration?.title = "记一客" + details
    }
    tray.changed = { [weak self] counts in
      self?.pendingOrder?.pieces = counts
      if let current = self?.pendingOrder { update(current) }
    }
    update(sale)
    if shift.supplies.isEmpty {
      dock.addArrangedSubview(submit)
    } else {
      let strip = supplyStrip(shift.supplies, packs: sale.packs) { [weak self] id, count in
        self?.pendingOrder?.packs[id] = count
      }
      let toggle = UIButton(type: .system)
      toggle.widthAnchor.constraint(equalToConstant: 74).isActive = true
      func showSupplies(_ expanded: Bool, on toggle: UIButton) {
        strip.isHidden = !expanded
        var style = UIButton.Configuration.tinted()
        style.title = "耗材"
        style.baseForegroundColor = green
        style.baseBackgroundColor = green
        style.cornerStyle = .large
        style.imagePlacement = .trailing
        style.imagePadding = 5
        style.contentInsets = .zero
        style.image = UIImage(
          systemName: expanded ? "chevron.up" : "chevron.down",
          withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
        toggle.configuration = style
        toggle.accessibilityLabel = expanded ? "收起耗材" : "展开耗材"
      }
      showSupplies(suppliesExpanded, on: toggle)
      toggle.addAction(
        UIAction { [weak self, weak toggle] _ in
          guard let self, let toggle else { return }
          suppliesExpanded.toggle()
          showSupplies(suppliesExpanded, on: toggle)
        }, for: .touchUpInside)
      let actions = row(submit, toggle)
      actions.alignment = .fill
      dock.addArrangedSubview(actions)
      dock.addArrangedSubview(strip)
    }
    let count = label("\(shift.sales.count) 单", 13, green.withAlphaComponent(0.75))
    count.textAlignment = .right
    add(row(label("本场流水", 18), count))
    if shift.sales.isEmpty {
      let empty = label("记下第一客后，流水会显示在这里", 13, green.withAlphaComponent(0.7))
      empty.textAlignment = .center
      add(card(empty))
    } else {
      add(
        Ledger(
          shift,
          remove: { [weak self] index in
            self?.confirmRemoval(shift, index: index) { [weak self] in self?.refresh() }
          }
        ) { [weak self] index in
          guard let self else { return }
          let editor = ReceiptEditor(
            shift: shift, index: index, reserved: pendingOrder?.pieces ?? [:])
          push(editor, "修改流水")
        })
    }
  }

  func configureActions(_ shift: Shift, loads: [Load]) {
    let adjust = UIAction(title: "本单调价", image: UIImage(systemName: "tag")) { [weak self] _ in
      guard let self, let order = pendingOrder else { return }
      let page = OrderPrices()
      page.loads = loads.filter { $0.count > 0 }
      page.prices = order.prices
      page.apply = { [weak self] in self?.pendingOrder?.prices = $0 }
      push(page, "本单调价")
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
    #if !DEBUG
      if !locating(shift.id),
        shift.place.isEmpty || shift.place == shift.position?.coordinates || shift.place == "未定位"
      {
        actions.append(
          UIAction(title: "重试获取地点", image: UIImage(systemName: "location")) {
            [weak self] _ in self?.locate(shift.id)
          })
      }
    #endif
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

// Align the symbols with the number while preserving separate, full-height tap targets.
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
  center.alignment = .center
  center.isUserInteractionEnabled = false
  center.translatesAutoresizingMaskIntoConstraints = false
  var current = value
  func adjust(_ delta: Int) -> UIButton {
    var style = UIButton.Configuration.plain()
    style.baseForegroundColor = green
    style.image = UIImage(
      systemName: delta < 0 ? "minus" : "plus",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold))
    style.contentInsets = .init(
      top: name.font.lineHeight, leading: delta > 0 ? 11 : 0,
      bottom: 0, trailing: delta < 0 ? 11 : 0)
    let b = UIButton(configuration: style)
    b.contentHorizontalAlignment = delta < 0 ? .trailing : .leading
    b.accessibilityLabel = (delta < 0 ? "减少" : "增加") + item.name
    b.addAction(
      UIAction { _ in
        current = max(0, current + delta)
        number.text = String(current)
        change(current)
      }, for: .touchUpInside)
    return b
  }
  let controls = row(adjust(-1), adjust(1))
  controls.alignment = .fill
  controls.spacing = 6
  controls.distribution = .fillEqually
  controls.addSubview(center)
  NSLayoutConstraint.activate([
    number.widthAnchor.constraint(lessThanOrEqualToConstant: 26),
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
  let height = scroll.heightAnchor.constraint(equalToConstant: 44)
  height.priority = UILayoutPriority(999)
  NSLayoutConstraint.activate([
    height,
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

private final class Receipt: UITableViewCell {
  init(sale: Sale, time: String, loads: [Load], pictures: [String: UIImage]) {
    super.init(style: .default, reuseIdentifier: nil)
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
    contentView.addSubview(content)
    NSLayoutConstraint.activate([
      content.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
      content.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
      content.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      flavors.heightAnchor.constraint(equalToConstant: 36),
    ])
    isAccessibilityElement = true
    accessibilityTraits = .button
    accessibilityLabel =
      ([time, count.text ?? ""] + names + [pending ? "金额待补" : money(sale.total)]).joined(
        separator: "，")
    accessibilityHint = "修改这笔流水"
  }
  required init?(coder: NSCoder) { fatalError() }
}

private final class Ledger: UITableView, UITableViewDataSource, UITableViewDelegate {
  private let shift: Shift
  private let edit: (Int) -> Void
  private let remove: (Int) -> Void
  private let clock = DateFormatter()
  private var pictures: [String: UIImage] = [:]

  init(_ shift: Shift, remove: @escaping (Int) -> Void, edit: @escaping (Int) -> Void) {
    self.shift = shift
    self.edit = edit
    self.remove = remove
    super.init(frame: .zero, style: .plain)
    clock.locale = Locale(identifier: "en_US_POSIX")
    clock.dateFormat = "HH:mm"
    for load in shift.loads {
      let original = Artwork.sticker.image(load.id, name: load.name)
      pictures[load.id] =
        original?.preparingThumbnail(of: CGSize(width: 84, height: 84)) ?? original
    }
    rowHeight = 52
    estimatedRowHeight = 0
    heightAnchor.constraint(equalToConstant: rowHeight * CGFloat(shift.sales.count)).isActive = true
    isScrollEnabled = false
    contentInsetAdjustmentBehavior = .never
    layer.cornerRadius = 18
    layer.cornerCurve = .continuous
    separatorInset = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
    separatorColor = green.withAlphaComponent(0.1)
    dataSource = self
    delegate = self
  }
  required init?(coder: NSCoder) { fatalError() }

  private func index(_ path: IndexPath) -> Int { shift.sales.count - 1 - path.row }
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    shift.sales.count
  }
  func tableView(_ tableView: UITableView, cellForRowAt path: IndexPath) -> UITableViewCell {
    let sale = shift.sales[index(path)]
    return Receipt(
      sale: sale, time: clock.string(from: sale.time), loads: shift.loads, pictures: pictures)
  }
  func tableView(_ tableView: UITableView, didSelectRowAt path: IndexPath) {
    deselectRow(at: path, animated: true)
    edit(index(path))
  }
  func tableView(
    _ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt path: IndexPath
  )
    -> UISwipeActionsConfiguration?
  {
    let target = index(path)
    let action = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
      // The row stays until the confirmation and disk write both succeed.
      done(false)
      self?.remove(target)
    }
    action.backgroundColor = coral
    let config = UISwipeActionsConfiguration(actions: [action])
    config.performsFirstActionWithFullSwipe = false
    return config
  }
}

extension Page {
  fileprivate func confirmRemoval(_ shift: Shift, index: Int, onSuccess: @escaping () -> Void) {
    view.endEditing(true)
    let sale = shift.sales[index]
    let time = sale.time.formatted(date: .omitted, time: .shortened)
    let detail = sale.quantity == 0 ? "仅记客" : "\(sale.quantity) 个 · " + money(sale.total)
    let packs = sale.packs.values.reduce(0, +)
    let prompt = UIAlertController(
      title: "删除第 \(index + 1) 单？",
      message: "\(time) · \(detail)\n将退回 \(sale.quantity) 个寿司和 \(packs) 件耗材。删除后无法恢复。",
      preferredStyle: .alert)
    prompt.addAction(UIAlertAction(title: "取消", style: .cancel))
    prompt.addAction(
      UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
        guard let self else { return }
        guard var current = book.active, current.id == shift.id,
          current.sales.count == shift.sales.count, current.sales[index] == sale
        else {
          alert("流水已变更，请返回后重试")
          return
        }
        current.sales.remove(at: index)
        if write({ $0.active = current }) { onSuccess() }
      })
    present(prompt, animated: true)
  }
}

// MARK: - 修改流水

private final class ReceiptEditor: EditingPage {
  private struct Draft: Equatable {
    let pieces: Counts
    let packs: Counts
    let amount: String
    let lines: [String: String]
  }

  private let shift: Shift
  private let index: Int
  private let reserved: Counts
  private var order: Sale
  private let amount = field("", numeric: true)
  private let breakdown = label("", 12)
  private var heldAmount: String?
  private var lineFields = [String: UITextField]()
  private var lineCaptions = [String: UILabel]()
  private var invalidFlavor: String?
  private var lineEntries: [String: String] {
    lineFields.filter { order.pieces[$0.key] != nil }.mapValues { $0.entry }
  }
  private let units = label("", 13)

  init(shift: Shift, index: Int, reserved: Counts) {
    self.shift = shift
    self.index = index
    self.reserved = reserved
    order = shift.order(editing: index)
    super.init(nibName: nil, bundle: nil)
  }
  required init?(coder: NSCoder) { fatalError() }

  override func refresh() {
    if !isTrackingDraft { super.refresh() }
  }

  override func drawPage() {
    let trash = UIBarButtonItem(
      systemItem: .trash,
      primaryAction: UIAction { [weak self] _ in
        guard let self else { return }
        confirmRemoval(shift, index: index) { [weak self] in self?.back() }
      })
    trash.accessibilityLabel = "删除本单"
    trash.tintColor = coral
    navigationItem.rightBarButtonItem = trash
    let time = order.time.formatted(date: .omitted, time: .shortened)
    let receipt = label("第 \(index + 1) 单   ·   \(time)", 14)
    units.textAlignment = .right
    add(row(receipt, units))

    let flavors = card()
    flavors.spacing = 6
    for load in shift.available(editing: index) {
      let limit = max(0, load.count - reserved[load.id, default: 0])
      flavors.addArrangedSubview(flavorRow(load, limit: limit))
    }
    add(label("寿司明细", 18), flavors)
    if !reserved.isEmpty { add(label("已为营业页选中的寿司预留数量", 12)) }

    if !shift.supplies.isEmpty {
      let supplies = card()
      supplies.spacing = 6
      for item in shift.supplies {
        let controls = step(order.packs[item.id, default: 0]) { [weak self] n in
          self?.order.packs[item.id] = n
        }
        supplies.addArrangedSubview(
          line(item.name, item.unit, Artwork.supply.image(item.id, name: item.name), controls))
      }
      add(label("本单耗材", 18), supplies)
    }

    amount.font = .monospacedDigitSystemFont(ofSize: 21, weight: .bold)
    amount.textColor = green
    amount.textAlignment = .right
    amount.adjustsFontSizeToFitWidth = true
    amount.minimumFontSize = 13
    amount.clearButtonMode = .whileEditing
    amount.accessibilityLabel = "实收总价，元"
    amount.text = order.manualTotal.map { yuan(Double($0)) }
    amount.addAction(UIAction { [weak self] _ in self?.updateAmount() }, for: .editingChanged)
    let caption = UIStackView(arrangedSubviews: [label("实收总价", 18), breakdown])
    caption.axis = .vertical
    caption.spacing = 3
    let payment = row(caption, label("¥", 19), amount)
    amount.widthAnchor.constraint(equalTo: payment.widthAnchor, multiplier: 0.43).isActive = true
    dock.addArrangedSubview(payment)
    dock.addArrangedSubview(button("保存修改", true) { [weak self] in self?.save() })
    updateAmount()
    trackDraft(
      "流水",
      read: { [unowned self] in
        Draft(pieces: order.pieces, packs: order.packs, amount: amount.entry, lines: lineEntries)
      }, save: { [weak self] in self?.save() })
  }

  private func flavorRow(_ load: Load, limit: Int) -> UIView {
    let id = load.id
    let price = order.prices[id] ?? load.price
    let input = field("", numeric: true)
    input.textAlignment = .right
    input.textColor = green
    input.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
    input.adjustsFontSizeToFitWidth = true
    input.minimumFontSize = 11
    input.clearButtonMode = .whileEditing
    input.accessibilityLabel = load.name + "小计，元"
    input.addAction(
      UIAction { [weak self, weak input] _ in
        guard let self, let input else { return }
        let frame = input.convert(input.bounds, to: scroll)
        scroll.scrollRectToVisible(frame.insetBy(dx: 0, dy: -12), animated: true)
      }, for: .editingDidBegin)
    input.text = order.lineTotals?[id].map { yuan(Double($0)) }
    input.widthAnchor.constraint(equalToConstant: 108).isActive = true
    input.addAction(
      UIAction { [weak self] _ in
        // A line edit replaces a previous whole-order override.
        self?.amount.text = nil
        self?.updateAmount()
      }, for: .editingChanged)
    lineFields[id] = input
    let caption = label("小计", 13)
    lineCaptions[id] = caption
    let payment = row(caption, label("¥", 15), input)
    let group = UIStackView()
    group.axis = .vertical
    group.spacing = 3
    let controls = step(order.pieces[id, default: 0], range: 0...max(1, limit)) {
      [weak self, weak group] n in
      guard let self, let group else { return }
      order.pieces[id] = n > 0 ? n : nil
      if n == 0 {
        payment.removeFromSuperview()
      } else if payment.superview == nil {
        group.addArrangedSubview(payment)
      }
      updateAmount()
    }
    controls.isUserInteractionEnabled = limit > 0
    controls.alpha = limit == 0 ? 0.4 : 1
    let detail = money(price) + " / 个" + (limit == 0 ? " · 无余量" : "")
    group.addArrangedSubview(
      line(load.name, detail, Artwork.sticker.image(id, name: load.name), controls))
    if order.pieces[id] != nil { group.addArrangedSubview(payment) }
    return group
  }

  private func updateLines() {
    invalidFlavor = nil
    var totals = Counts()
    for load in shift.loads {
      let id = load.id
      guard let n = order.pieces[id], let input = lineFields[id] else { continue }
      let automatic = n * (order.prices[id] ?? load.price)
      input.attributedPlaceholder = NSAttributedString(
        string: yuan(Double(automatic)), attributes: [.foregroundColor: green])
      let caption = lineCaptions[id]
      caption?.textColor = green
      if !input.entry.isEmpty {
        guard let cents = Sale.parseTotal(input.entry) else {
          invalidFlavor = load.name
          caption?.text = "请检查小计"
          caption?.textColor = coral
          continue
        }
        totals[id] = cents
      }
      let savings = n * load.price - (totals[id] ?? automatic)
      caption?.text = savings > 0 ? "折价小计 · 省 " + money(savings) : "小计"
    }
    order.lineTotals = totals.isEmpty ? nil : totals
  }

  private func line(_ name: String, _ detail: String, _ image: UIImage?, _ controls: UIView)
    -> UIView
  {
    let picture = UIImageView(image: image)
    picture.contentMode = .scaleAspectFit
    picture.widthAnchor.constraint(equalToConstant: 42).isActive = true
    picture.heightAnchor.constraint(equalToConstant: 48).isActive = true
    let title = label(name, 15)
    let subtitle = label(detail, 12, green.withAlphaComponent(0.72))
    let text = UIStackView(arrangedSubviews: [title, subtitle])
    text.axis = .vertical
    text.spacing = 3
    for field in [title, subtitle] {
      field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
      field.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
    }
    return row(picture, text, controls)
  }

  private func updateAmount() {
    updateLines()
    units.text = order.quantity == 0 ? "仅记客" : "共 \(order.quantity) 个"
    // Switching the last piece to another flavor can briefly leave the list empty.
    if order.quantity == 0 && amount.isEnabled {
      heldAmount = amount.text
      amount.text = nil
    } else if order.quantity > 0 && !amount.isEnabled {
      amount.text = heldAmount
      heldAmount = nil
    }
    amount.isEnabled = order.quantity > 0
    if !amount.isEnabled {
      breakdown.text = "选好寿司后可改价"
    } else {
      breakdown.text = amount.entry.isEmpty ? "自动合计 · 点金额改价" : "商品小计 " + money(order.subtotal)
    }
    if invalidFlavor != nil { breakdown.text = "请检查各款小计" }
    let value = amount.isEnabled && invalidFlavor == nil ? yuan(Double(order.subtotal)) : "—"
    amount.attributedPlaceholder = NSAttributedString(
      string: value, attributes: [.foregroundColor: green])
  }

  private func save() {
    updateLines()
    if let invalidFlavor { return alert(invalidFlavor + "的小计需为非负金额，最多两位小数") }
    var revised = order
    if amount.entry.isEmpty {
      revised.manualTotal = nil
    } else {
      guard let cents = Sale.parseTotal(amount.entry) else { return alert("请填写非负金额，最多两位小数") }
      revised.manualTotal = cents
    }
    guard book.active?.id == shift.id, book.active?.sales == shift.sales else {
      return alert("流水已变更，请返回后重试")
    }
    if write({ $0.active?.record(revised, editing: index) }) { back() }
  }
}
