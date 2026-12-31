import UIKit

extension Stall {
  func run(_ shift: Shift) {
    let edit = editingSale
    let old = edit.map { shift.sales[$0] }
    var sale = old ?? Sale()
    var loads = shift.loads
    for k in loads.indices {
      let id = loads[k].id
      loads[k].count -= shift.logged(id) - (old?.pieces[id] ?? 0)
      sale.prices[id] = sale.prices[id] ?? loads[k].price
    }
    let waiting = shift.sales.filter { $0.pieces.isEmpty }.count
    let total = shift.sales.reduce(0) { $0 + $1.total }
    add(
      label("\(shift.guests) 客    已记 " + money(total), 24),
      label(
        shift.place + "   " + shift.start.formatted(date: .omitted, time: .shortened)
          + " 开摊   ·   \(waiting) 单待补", 14, coral))
    if edit != nil {
      add(
        button("退出本单修改") { [unowned self] in
          editingSale = nil
          refresh()
        })
    }
    let tray = Tray(loads, selectable: true)
    let detail = label("", 16)
    let save = button("＋ 记一客", true) {}
    detail.numberOfLines = 2
    let record = { [weak host = self] in
      if !sale.pieces.isEmpty { sale.loose = 0 }
      var next = shift
      if let edit {
        next.sales[edit] = sale
      } else {
        sale.time = shift.timestamp()
        next.sales.append(sale)
      }
      if host?.write({ $0.active = next }) == true {
        host?.editingSale = nil
        host?.refresh()
        host?.scroll.contentOffset = .zero
      }
    }
    let show = { [weak submit = save] in
      let n = sale.pieces.values.reduce(0, +)
      detail.text =
        n == 0
        ? "点选或单指划选，双指上下滚动"
        : loads.filter { sale.pieces[$0.id] != nil }.map {
          $0.name + " ×" + String(sale.pieces[$0.id] ?? 0)
        }.joined(separator: "，")
      let caption =
        n > 0
        ? "\(n) 个   " + money(sale.total) : "仅记客数" + (sale.loose > 0 ? " · \(sale.loose) 个" : "")
      submit?.configuration?.title = (edit == nil ? "＋ \(sale.guests) 客    " : "保存修改    ") + caption
    }
    let saveAction = UIAction { _ in record() }
    save.addAction(saveAction, for: .touchUpInside)
    var cursor = 0
    for l in loads {
      let n = sale.pieces[l.id] ?? 0
      tray.selected.formUnion(cursor..<(cursor + n))
      cursor += l.count
    }
    tray.changed = { counts in
      sale.pieces = counts
      show()
    }
    add(tray)
    dock.addArrangedSubview(detail)
    dock.addArrangedSubview(save)
    if waiting > 0 { add(label("余量待核对 · 只扣除已选口味的销量", 13, coral)) }
    let prices = UIStackView()
    prices.axis = .vertical
    prices.spacing = 6
    func renderPrices(_ prices: UIStackView) {
      prices.arrangedSubviews.forEach { $0.removeFromSuperview() }
      for l in loads where l.count > 0 {
        prices.addArrangedSubview(
          card(
            label(l.name + "   余 \(l.count)   原价 " + money(l.price)),
            priceBar(sale.prices[l.id] ?? l.price) { [weak prices] v in
              sale.prices[l.id] = min(l.price, v)
              if let prices { renderPrices(prices) }
              show()
            }))
      }
    }
    renderPrices(prices)
    func discount(_ f: (Int) -> Int) {
      for l in loads { sale.prices[l.id] = f(l.price) }
      show()
      renderPrices(prices)
    }
    dock.insertArrangedSubview(
      row(
        button("原价") { discount { $0 } }, button("每个减 1") { discount { max(0, $0 - 100) } },
        button("八折") { discount { Int((Double($0) * 0.8).rounded()) } },
        button("清空") { [weak tray] in tray?.clear() }), at: 1)
    let packRows = UIStackView()
    packRows.axis = .vertical
    func packs() {
      packRows.arrangedSubviews.forEach { $0.removeFromSuperview() }
      for p in shift.supplies {
        sale.packs[p.id] = sale.packs[p.id] ?? p.perGuest
        packRows.addArrangedSubview(
          row(label(p.name), step(sale.packs[p.id] ?? 0) { sale.packs[p.id] = $0 }))
      }
    }
    add(
      row(
        label("本单客数"),
        step(sale.guests, range: 1...99) { n in
          for p in shift.supplies {
            sale.packs[p.id] = max(0, (sale.packs[p.id] ?? 0) + (n - sale.guests) * p.perGuest)
          }
          sale.guests = n
          packs()
          show()
        }),
      row(
        label("未分口味个数"),
        step(sale.loose) {
          sale.loose = $0
          show()
        }))
    packs()
    add(packRows)
    show()
    add(button("单品调价与余量") { prices.isHidden.toggle() }, prices)
    prices.isHidden = true
    if edit == nil {
      add(
        row(
          button("中途补货") { [unowned self] in
            let p = Refill()
            p.shift = shift
            push(p, "中途补货")
          }, button("收摊核对") { [unowned self] in closeShift(shift) }))
      if !shift.sales.isEmpty {
        add(
          button("撤销上一单") { [unowned self] in
            alert("撤销上一单并退回耗材？") { [weak self] in
              if self?.write({ $0.active?.sales.removeLast() }) == true { self?.refresh() }
            }
          })
      }
      add(label("本场流水", 19))
      for j in shift.sales.indices.reversed() {
        let s = shift.sales[j]
        add(
          button(
            s.time.formatted(date: .omitted, time: .shortened) + "    \(s.guests) 客    "
              + (s.pieces.isEmpty ? "待补口味" : money(s.total)) + "    修改"
          ) { [unowned self] in
            editingSale = j
            refresh()
            scroll.contentOffset = .zero
          })
      }
    }
  }
  func closeShift(_ shift: Shift) {
    let p = Closing()
    p.shift = shift
    push(p, "收摊核对")
  }
}
