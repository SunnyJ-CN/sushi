import UIKit

final class Closing: Page {
  var shift = Shift()
  private var historical = false
  #if DEBUG
    private let begin = UIDatePicker()
    private let end = UIDatePicker()
  #endif

  override func viewDidLoad() {
    super.viewDidLoad()
    historical = shift.end != nil
    shift.prepare()
    #if DEBUG
      begin.date = shift.start
      end.date = shift.end ?? shift.timestamp()
    #endif
  }

  override func drawPage() {
    let sold = shift.loads.reduce(0) { $0 + shift.sold($1) }
    let unsold = shift.loads.reduce(0) { $0 + $1.count } - sold
    let waiting = shift.sales.filter { $0.pieces.isEmpty }.count
    let revenue = label(money(shift.revenue), 32)
    let profit = label("毛利  " + (shift.profit.map(money) ?? "待补成本"), 16)
    profit.textAlignment = .right
    add(
      card(
        label("营业额", 13), row(revenue, profit),
        label("\(shift.guests) 客     售出 \(sold) 个     未售 \(unsold) 个", 16),
        label("食材 " + (shift.foodCost.map(money) ?? "待补") + "    耗材 " + money(shift.packCost), 13)))
    if !historical && waiting > 0 {
      add(label("还有 \(waiting) 单仅记了客数和耗材，未计收入。可返回流水补录。", 14, coral))
    }
    let details = card()
    for load in shift.loads {
      let image = UIImageView(image: Artwork.sticker.image(load.id, name: load.name))
      image.contentMode = .scaleAspectFit
      image.widthAnchor.constraint(equalToConstant: 44).isActive = true
      image.heightAnchor.constraint(equalToConstant: 48).isActive = true
      let count = shift.sold(load)
      let discount = shift.sheet[load.id]?.discounted ?? 0
      let caption =
        "售出 \(count)   未售 \(load.count - count)" + (discount > 0 ? "   折价 \(discount)" : "")
      let text = UIStackView(arrangedSubviews: [label(load.name, 16), label(caption, 12)])
      text.axis = .vertical
      text.spacing = 4
      let income = label(money(shift.amount(load)), 17)
      income.textAlignment = .right
      income.setContentCompressionResistancePriority(.required, for: .horizontal)
      details.addArrangedSubview(row(image, text, income))
    }
    add(label("口味明细", 18), details)
    if !historical {
      add(label("未售寿司不计收入，食材成本已全部计入。", 13))
    }
    if !shift.place.isEmpty { add(label(shift.place, 14)) }
    #if DEBUG
      add(card(row(label("开摊"), begin), row(label("收摊"), end)))
    #else
      let start = shift.start.formatted(date: .abbreviated, time: .shortened)
      let endLabel = shift.end?.formatted(date: .abbreviated, time: .shortened) ?? "确认时自动记录"
      add(card(label("开摊    " + start), label("收摊    " + endLabel)))
    #endif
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
      let counts = shift.loads.compactMap { l in r.counts[l.id].map { l.name + " ×" + String($0) } }
      add(
        label(
          r.time.formatted(date: .omitted, time: .shortened) + " 补货  "
            + counts.joined(separator: "、"), 14))
    }
    dock.addArrangedSubview(
      button(historical ? "保存记录" : "确认收摊", true) { [weak self] in
        guard let self else { return }
        if historical { return finish() }
        let reminder = waiting > 0 ? "\n\(waiting) 单未补口味，未计收入。" : ""
        alert("售出 \(sold) 个，未售 \(unsold) 个，营业额 " + money(shift.revenue) + "。\(reminder)\n确认收摊？") {
          [weak self] in
          self?.finish()
        }
      })
  }

  private func finish() {
    #if DEBUG
      shift.start = begin.date
      shift.end = end.date
    #else
      if !historical { shift.end = Date() }
    #endif
    if let error = shift.problem { return alert(error) }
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
