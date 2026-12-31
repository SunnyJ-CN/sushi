import UIKit

class Closing: Page {
  var shift = Shift()
  let end = UIDatePicker()
  let priceSummary = label("", 18)
  var newPrices = Counts()
  override func viewDidLoad() {
    super.viewDidLoad()
    shift.prepare()
    end.date = shift.end ?? shift.timestamp()
  }
  func update() {
    shift.end = end.date
    priceSummary.text =
      shift.problem
      ?? ("营业额 " + money(shift.revenue) + "   毛利 " + (shift.profit.map(money) ?? "缺成本"))
  }
  override func drawPage() {
    #if DEBUG
      let begin = UIDatePicker()
      begin.date = shift.start
      begin.addAction(
        UIAction { [unowned self, weak begin] _ in
          shift.start = begin?.date ?? shift.start
          update()
        }, for: .valueChanged)
      add(label("开摊与收摊时间", 18), begin, end)
    #else
      add(
        label("开摊  " + shift.start.formatted(date: .abbreviated, time: .shortened), 16),
        label(shift.place, 14), row(label("收摊", 16), end))
    #endif
    add(
      label("按口味盘点。报废和赠送自留都不算收入。已记折价自动带入，只需增加漏记的部分。现金和电子支付统一按售价计算。"))
    let adjustment = shift.sales.reduce(0) { $0 + $1.total - $1.subtotal }
    if adjustment != 0 {
      add(label("已计入整单调价 " + money(adjustment) + "，各口味按小计分摊。", 14))
    }
    if shift.profit == nil {
      add(
        button("用当前档案补全缺失成本") { [unowned self] in
          for index in shift.loads.indices where shift.loads[index].cost == nil {
            let id = shift.loads[index].id
            shift.loads[index].cost = book.cost(id)
          }
          for index in shift.supplies.indices where shift.supplies[index].price == 0 {
            if let current = book.item(shift.supplies[index].id) {
              shift.supplies[index].price = current.price
              shift.supplies[index].size = current.size
            }
          }
          refresh()
          if shift.profit == nil { alert("请补齐原料制作记录和已使用耗材的价格后再试") }
        })
    }
    for r in shift.restocks {
      add(
        label(
          r.time.formatted(date: .omitted, time: .shortened) + " 补货  "
            + shift.loads.compactMap { l in r.counts[l.id].map { l.name + " ×" + String($0) } }
            .joined(separator: "、"), 14))
    }
    for l in shift.loads {
      let t = shift.sheet[l.id] ?? Tally()
      let box = card(
        label(l.name + "   ×\(l.count)    " + money(l.price), 19),
        label("详记 \(shift.logged(l.id)) 个，含折价 \(shift.recordedDiscounts(l).values.reduce(0,+)) 个"))
      let result = label("", 15, coral)
      let show = { [unowned self] in
        guard let a = shift.sheet[l.id] else { return }
        result.text = "售出 \(shift.sold(l)) 个，其中折价 \(a.discounted) 个    " + money(shift.amount(l))
        update()
      }
      box.addArrangedSubview(
        row(
          label("报废"),
          step(t.waste, range: 0...l.count) { [unowned self] n in
            shift.sheet[l.id]?.waste = n
            show()
          }))
      box.addArrangedSubview(
        row(
          label("赠送 / 自留"),
          step(t.other, range: 0...l.count) { [unowned self] n in
            shift.sheet[l.id]?.other = n
            show()
          }))
      for price in t.discounts.keys.sorted() {
        let minCount = shift.recordedDiscounts(l)[price] ?? 0
        box.addArrangedSubview(
          row(
            label("折至 " + money(Int(price) ?? 0)),
            step(t.discounts[price] ?? 0, range: minCount...l.count) { [unowned self] n in
              shift.sheet[l.id]?.discounts[price] = n
              show()
            }))
      }
      if l.price > 0 {
        let initial = max(0, l.price - 100)
        box.addArrangedSubview(
          priceBar(newPrices[l.id] ?? initial) { [unowned self] in newPrices[l.id] = $0 })
        box.addArrangedSubview(
          button("按上方单价补记折价 1 个") { [unowned self] in
            let price = newPrices[l.id] ?? initial
            guard price < l.price else { return alert("请选择低于原价的金额") }
            let key = String(price)
            guard (shift.sheet[l.id]?.discounted ?? 0) < l.count else { return alert("超过带出数量") }
            shift.sheet[l.id]?.discounts[key, default: 0] += 1
            refresh()
          })
      }
      box.addArrangedSubview(result)
      show()
      add(box)
    }
    add(
      priceSummary,
      button("确认收摊", true) { [unowned self] in
        update()
        if let error = shift.problem { return alert(error) }
        #if !DEBUG
          guard end.date <= Date() else { return alert("收摊时间不能晚于现在") }
        #endif
        let n = shift.loads.reduce(0) { $0 + shift.sold($1) }
        alert("共售出 \(n) 个，营业额 " + money(shift.revenue) + "。未报废或自留的余量都按已售计算，确认吗？") { [weak self] in
          self?.finish()
        }
      })
  }
  func finish() {
    if write({ b in
      if let index = b.shifts.firstIndex(where: { $0.id == shift.id }) {
        b.shifts[index] = shift
      } else {
        b.shifts.append(shift)
        b.active = nil
      }
    }) {
      if let nav = navigationController, nav.viewControllers.first is Stall {
        nav.dismiss(animated: true) {
          nav.popToRootViewController(animated: false)
        }
      } else {
        back()
      }
    }
  }
}
