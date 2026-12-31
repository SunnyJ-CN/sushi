import UIKit

class Dashboard: Page {
  let cal = Calendar.current
  var day = Date(), span = 7
  var region = "全部地点", metric = "营业额", order = "销量", period = "当天"
  var source: [Shift] { book.shifts.filter { region == "全部地点" || $0.place == region } }
  func date(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: day) ?? day }
  func daily(_ d: Date) -> Report { Report(source.filter { cal.isDate($0.start, inSameDayAs: d) }) }
  func value(_ r: Report) -> Int? {
    metric == "营业额" ? r.revenue : metric == "毛利" ? r.profit : r.waste
  }
  func display(_ n: Int?) -> String { n.map { metric == "报废" ? "\($0)个" : money($0) } ?? "缺成本" }
  override func drawPage() {
    let places = Set(book.shifts.map(\.place)).subtracting([""])
    let filter = button(region) {}
    filter.menu = UIMenu(
      children: (["全部地点"] + places.sorted()).map { place in
        UIAction(title: place) { [weak self] _ in
          self?.region = place
          self?.refresh()
        }
      })
    filter.showsMenuAsPrimaryAction = true
    add(
      row(
        label("营业手帐", 24), filter,
        button("今天") { [unowned self] in
          day = Date()
          refresh()
        }))
    if let s = book.active { add(label("营业中 · \(s.guests) 客，本场收摊后计入看板", 14, coral)) }
    let d = daily(day)
    add(
      card(
        label(day.formatted(.dateTime.year().month().day().weekday()), 17),
        label(d.shifts.isEmpty ? "当天暂无收摊记录" : money(d.revenue), 30, coral),
        label(
          "预估毛利 " + (d.profit.map(money) ?? "缺成本") + "    毛利率 "
            + (d.profit.map { ratio($0, d.revenue) } ?? "—")),
        label(
          "\(d.guests) 客    客单 "
            + (d.guests == 0 ? "—" : money(Int((Double(d.revenue) / Double(d.guests)).rounded())))
            + "    售出 \(d.sold)/\(d.total) 个"),
        label("售出率 " + ratio(d.sold, d.total) + "    折价 \(d.discounted)    报废 \(d.waste)")))
    add(
      choice(["营业额", "毛利", "报废"], selected: metric) { [unowned self] in
        metric = $0
        refresh()
      })
    calendar()
    let range = (1 - span...0).map { daily(date($0)) }
    let report = Report(range.flatMap(\.shifts))
    let mode = choice(["7 天", "30 天"], selected: "\(span) 天") { [unowned self] in
      span = $0 == "7 天" ? 7 : 30
      refresh()
    }
    let chart = Bars()
    chart.numbers = range.map { $0.shifts.isEmpty ? nil : value($0) }
    chart.heightAnchor.constraint(equalToConstant: 126).isActive = true
    add(
      card(
        row(label(metric + "趋势", 19), mode),
        label("累计 " + display(value(report)) + "   活跃 \(range.filter{!$0.shifts.isEmpty}.count) 天"),
        chart,
        row(
          label(date(1 - span).formatted(.dateTime.month().day()), 12),
          label("峰值 " + display(chart.numbers.compactMap { $0 }.max()), 12),
          label(day.formatted(.dateTime.month().day()), 12))))
    add(
      choice(["当天", "趋势区间"], selected: period) { [unowned self] in
        period = $0
        refresh()
      })
    breakdown(period == "当天" ? d : report)
    add(button("本机账本备份"){[unowned self] in push(Backups(),"本机账本备份")})
    for s in d.shifts {
      let caption =
        s.start.formatted(date: .omitted, time: .shortened) + " – "
        + (s.end?.formatted(date: .omitted, time: .shortened) ?? "") + "   " + s.place + " "
        + s.weather
      add(
        card(
          label(caption, 18),
          label("食材 " + (s.foodCost.map(money) ?? "待补") + "   耗材 " + money(s.packCost)),
          label(
            s.supplies.map { p in
              p.name + " ×" + String(s.sales.reduce(0) { $0 + $1.packs[p.id, default: 0] })
            }.joined(separator: "  "), 13),
          button("查看并更正收摊记录") { [unowned self] in
            let p = Closing()
            p.shift = s
            push(p, "核对历史记录")
          }))
    }
  }
  func calendar() {
    let box = card(
      row(
        button("‹") { [unowned self] in self.moveMonth(-1) },
        label(day.formatted(.dateTime.year().month()), 18),
        button("›") { [unowned self] in self.moveMonth(1) }))
    let first = cal.dateInterval(of: .month, for: day)!.start
    let offset = (cal.component(.weekday, from: first) + 5) % 7
    let count = cal.range(of: .day, in: .month, for: day)!.count
    let names = row()
    names.distribution = .fillEqually
    for name in "一二三四五六日" {
      let l = label(String(name), 13)
      l.textAlignment = .center
      names.addArrangedSubview(l)
    }
    box.addArrangedSubview(names)
    for week in 0..<((count + offset + 6) / 7) {
      let line = row()
      line.distribution = .fillEqually
      line.spacing = 2
      for col in 0..<7 {
        let index = week * 7 + col - offset
        guard index >= 0, index < count, let d = cal.date(byAdding: .day, value: index, to: first)
        else {
          line.addArrangedSubview(UIView())
          continue
        }
        let r = daily(d)
        let selected = cal.isDate(day, inSameDayAs: d)
        let b = UIButton(type: .system)
        let n = value(r)
        let text =
          r.shifts.isEmpty
          ? " " : n.map { metric == "报废" ? String($0) : decimal(Double($0) / 100) } ?? "?"
        b.setTitle("\(index+1)\n" + text, for: .normal)
        b.titleLabel?.numberOfLines = 2
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        b.titleLabel?.textAlignment = .center
        b.titleLabel?.adjustsFontSizeToFitWidth = true
        b.setTitleColor(selected ? .white : green, for: .normal)
        b.backgroundColor = selected ? coral : r.shifts.isEmpty ? .clear : paper
        b.layer.cornerRadius = 9
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        b.addAction(
          UIAction { [weak self] _ in
            self?.day = d
            self?.refresh()
          }, for: .touchUpInside)
        line.addArrangedSubview(b)
      }
      box.addArrangedSubview(line)
    }
    add(box)
  }
  func moveMonth(_ n: Int) {
    day = cal.date(byAdding: .month, value: n, to: day) ?? day
    refresh()
  }
  func breakdown(_ r: Report) {
    add(
      label("口味表现", 20),
      choice(["销量", "收入", "报废", "折价"], selected: order) { [unowned self] in
        order = $0
        refresh()
      })
    func score(_ p: Product) -> Int {
      switch order {
      case "收入": return p.amount
      case "报废": return p.waste
      case "折价": return p.discounted
      default: return p.sold
      }
    }
    for p in r.products.values.sorted(by: { score($0) > score($1) }) {
      add(
        card(
          row(label(p.name, 17), label(money(p.amount), 18, coral)),
          label(
            "售出 \(p.sold)/\(p.count)   " + ratio(p.sold, p.count)
              + "   折价 \(p.discounted)   报废 \(p.waste)"),
          label("扣食材后 " + (p.margin.map(money) ?? "缺成本"), 14)))
    }
    add(label("半小时客流与销量", 20), label("已知时段 \(r.known) 个，未分时段 \(r.sold-r.known) 个", 14, coral))
    let peak = max(r.timed.values.max() ?? 0, 1)
    for k in r.traffic.keys.sorted() {
      let n = r.timed[k] ?? 0
      let bar = UIProgressView(progressViewStyle: .default)
      bar.progress = Float(n) / Float(peak)
      add(
        row(
          label(String(format: "%02d:%02d", k / 2, k % 2 * 30)), bar,
          label("\(r.traffic[k] ?? 0) 客  \(n) 个")))
    }
  }
}
class Bars: UIView {
  var numbers: [Int?] = []
  override func draw(_ rect: CGRect) {
    let v = numbers.compactMap { $0 }
    let high = max(v.max() ?? 0, 0)
    let low = min(v.min() ?? 0, 0)
    let scale = (bounds.height - 10) / CGFloat(max(1, high - low))
    let zero = 5 + CGFloat(high) * scale
    let pitch = bounds.width / CGFloat(max(1, numbers.count))
    let line = UIBezierPath()
    line.move(to: CGPoint(x: 0, y: zero))
    line.addLine(to: CGPoint(x: bounds.width, y: zero))
    green.withAlphaComponent(0.3).setStroke()
    line.stroke()
    for (i, n) in numbers.enumerated() {
      guard let n else { continue }
      let h = CGFloat(n) * scale
      (n < 0 ? coral : green).setFill()
      UIBezierPath(
        roundedRect: CGRect(
          x: CGFloat(i) * pitch + pitch * 0.14, y: min(zero, zero - h), width: pitch * 0.72,
          height: max(abs(h), 2)), cornerRadius: 3
      ).fill()
    }
  }
  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
  }
  required init?(coder: NSCoder) { fatalError() }
}
