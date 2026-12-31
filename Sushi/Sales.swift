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
    style.baseBackgroundColor = coral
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
