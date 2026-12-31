import UIKit

func priceBar(_ value: Int, maximum: Int = .max, change: @escaping (Int) -> Void) -> UIView {
  let display = label(money(value), 18, coral)
  var current = value
  func bump(_ v: Int) -> UIButton {
    button(v > 0 ? "+\(decimal(Double(v)/100))" : "−\(decimal(Double(-v)/100))") {
      current = min(maximum, max(0, current + v))
      display.text = money(current)
      change(current)
    }
  }
  let bar = row(bump(-100), bump(-50), bump(50), bump(100))
  bar.distribution = .fillEqually
  return card(display, bar)
}
func choice(_ values: [String], selected: String, change: @escaping (String) -> Void)
  -> UISegmentedControl
{
  let s = UISegmentedControl(items: values)
  s.selectedSegmentIndex = values.firstIndex(of: selected) ?? 0
  s.addAction(
    UIAction { [weak s] _ in change(values[s?.selectedSegmentIndex ?? 0]) }, for: .valueChanged)
  return s
}
class Stall: Page, UIScrollViewDelegate {
  override func viewDidLoad() {
    super.viewDidLoad()
    scroll.delegate = self
    navigationItem.leftBarButtonItem = UIBarButtonItem(
      systemItem: .close,
      primaryAction: UIAction { [weak self] _ in
        self?.navigationController?.dismiss(animated: true)
      })
  }
  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    for case let tray as Tray in list.arrangedSubviews { tray.updateWindow() }
  }
  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    scrollViewDidScroll(scroll)
  }
  weak var openingLabel: UILabel?
  func locating(_ id: String) -> Bool {
    #if DEBUG
      return false
    #else
      return locationRequests[id] != nil
    #endif
  }
  var draft = Shift()
  #if DEBUG
    let place = field("地点，如河畔夜市")
    let start = UIDatePicker()
    var initialized = false
  #else
    var locationRequests = [String: OpeningLocation]()
  #endif
  override func drawPage() {
    if let shift = book.active {
      title = "营业中"
      run(shift)
      return
    }
    navigationItem.rightBarButtonItems = nil
    pendingOrder = nil
    suppliesExpanded = true
    title = "开始出摊"
    #if DEBUG
      if !initialized {
        initialized = true
        place.text = book.shifts.last?.place
        start.date = Date()
      }
    #endif
    let items = book.items.filter { $0.kind == .sushi }
    draft.loads.removeAll { line in !items.contains { $0.id == line.id } }
    guard !items.isEmpty else { return add(card(label("先去寿司页添加口味。", 19))) }
    let weather = choice(["天气", "晴", "阴", "雨", "雪"], selected: draft.weather) { [unowned self] in
      draft.weather = $0 == "天气" ? "" : $0
    }
    #if DEBUG
      add(card(place, start, weather))
    #else
      add(card(label("开始营业时自动记录时间和当前位置", 14), weather))
    #endif
    if let previous = book.shifts.last {
      add(
        button("沿用上次清单") { [unowned self] in
          draft.loads = previous.loads.compactMap { l in book.item(l.id).map { load($0, l.count) } }
          refresh()
        })
    }
    add(label("按点选顺序摆入木盒", 20))
    for item in items {
      if let k = draft.loads.firstIndex(where: { $0.id == item.id }) {
        let l = draft.loads[k]
        let amount = step(l.count) { [unowned self] n in
          draft.loads[k].count = n
          updatePreview()
        }
        add(
          card(
            row(label(l.name, 17), amount),
            row(
              button("＋10") { [unowned self] in
                draft.loads[k].count += 10
                refresh()
              },
              button("移出") { [unowned self] in
                draft.loads.remove(at: k)
                refresh()
              }), priceBar(l.price) { [unowned self] in draft.loads[k].price = $0 }))
      } else {
        add(
          button("＋  " + item.name + "     " + money(load(item, 10).price)) { [unowned self] in
            draft.loads.append(load(item, 10))
            refresh()
          })
      }
    }
    add(summary, preview)
    updatePreview()
    let supplies = book.items.filter { $0.kind == .pack }
    add(label("每客默认耗材", 19))
    for p in supplies {
      add(
        row(
          label(p.name + "（" + p.unit + "）"),
          step(p.perGuest) { [unowned self] n in
            write { b in
              if let j = b.items.firstIndex(where: { $0.id == p.id }) { b.items[j].perGuest = n }
            }
          }))
    }
    if supplies.contains(where: { $0.price == 0 }) {
      add(label("请在耗材页设置价格。使用未定价耗材将无法估算毛利。", 14, coral))
    }
    add(
      button("开始营业", true) { [unowned self] in
        var next = draft
        next.loads.removeAll { $0.count <= 0 }
        guard !next.loads.isEmpty else { return alert("请选择寿司") }
        #if DEBUG
          next.simulateStart(start.date, place: place.entry)
        #endif
        next.supplies = book.items.filter { $0.kind == .pack }
        for i in next.loads.indices { next.loads[i].cost = book.cost(next.loads[i].id) }
        self.openStall(next)
      })
  }
  func openStall(_ next: Shift) {
    guard book.active == nil else { return }
    #if !DEBUG
      var next = next
      next.start = Date()
    #endif
    if write({ $0.active = next }) {
      draft = Shift()
      #if DEBUG
        initialized = false
      #endif
      refresh()
      scroll.contentOffset = .zero
      #if !DEBUG
        let id = next.id
        DispatchQueue.main.async { [weak self] in self?.locate(id) }
      #endif
    }
  }
  let summary = label("", 20)
  let preview = Tray([])
  func updatePreview() {
    preview.loads = draft.loads
    preview.loadImages()
    preview.invalidateIntrinsicContentSize()
    preview.redraw()
    summary.text = "今日木盒    \(preview.total) 个"
  }
  func load(_ item: Item, _ n: Int) -> Load {
    let previous = book.shifts.sorted { $0.start > $1.start }.lazy.compactMap {
      $0.loads.first { $0.id == item.id }
    }.first
    return Load(
      id: item.id, name: item.name, count: n, price: previous?.price ?? item.price,
      cost: book.cost(item.id))
  }
  var suppliesExpanded = true
  var pendingOrder: Sale?
}
