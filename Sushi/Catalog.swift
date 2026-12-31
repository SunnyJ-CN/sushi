import UIKit

extension Page {
  var book: Book { Journal.shared.book }
  @discardableResult func write(_ change: (inout Book) -> Void) -> Bool {
    var b = book
    change(&b)
    do {
      try Journal.shared.save(b)
      return true
    } catch {
      alert("无法保存，请检查本机存储或备份。")
      return false
    }
  }
}
func step(_ initial: Int, range: ClosedRange<Int> = 0...9999, change: @escaping (Int) -> Void)
  -> UIView
{
  let s = UIStepper()
  s.maximumValue = Double(range.upperBound)
  s.minimumValue = Double(range.lowerBound)
  s.value = Double(initial)
  let value = label(String(initial), 17)
  s.addAction(
    UIAction { [weak s] _ in
      let n = Int(s?.value ?? 0)
      value.text = String(n)
      change(n)
    }, for: .valueChanged)
  return row(value, s)
}
class Catalog: Page {
  let kind: Kind
  let query = field("搜索名称")
  init(_ kind: Kind) {
    self.kind = kind
    super.init(nibName: nil, bundle: nil)
  }
  required init?(coder: NSCoder) { fatalError() }
  let results = UIStackView()
  override func viewDidLoad() {
    super.viewDidLoad()
    results.axis = .vertical
    results.spacing = 10
    query.addAction(UIAction { [weak self] _ in self?.filter() }, for: .editingChanged)
  }
  override func drawPage() {
    add(
      row(
        label(kind.rawValue + "手帐", 24),
        button("＋ 添加", true) { [unowned self] in
          let p = Editor()
          p.kind = kind
          push(p, "添加" + kind.rawValue)
        }), query, results)
    if !book.items.contains(where: { $0.kind != .pack }) && kind != .pack {
      add(
        card(
          label("从第一份配方开始", 19), label("建议先建食材，再搭配寿司。也可导入 4 款示例军舰及其食材。"),
          button("导入示例") { [unowned self] in
            if write({ b in
              let sample = Book.sample()
              b.items += sample.items.filter { $0.kind != .pack }
            }) {
              refresh()
            }
          }))
    }
    filter()
  }
  func filter() {
    results.arrangedSubviews.forEach { $0.removeFromSuperview() }
    for i in book.items
    where i.kind == kind
      && (query.entry.isEmpty || i.name.localizedCaseInsensitiveContains(query.entry))
    {
      let price = book.cost(i.id).map { String(format: "¥%.3f", $0 / 100) } ?? "待记录"
      let info =
        kind == .sushi
        ? "售价 " + money(i.price) + "    成本 " + price
        : price + " / " + i.unit + (kind == .pack ? "    每客 ×\(i.perGuest)" : "")
      let detail = button("查看") { [unowned self] in
        let p = Detail()
        p.key = i.id
        push(p, i.name)
      }
      results.addArrangedSubview(
        card(
          row(
            thumbnail(i), label(i.name, 19), detail),
          label(info)))
    }
  }
}
class Editor: Page {
  var kind = Kind.food
  var original: Item?
  var parts = [String]()
  var unit = "克"
  var per = 1
  let name = field("名称"), size = field("净含量", "1", numeric: true), price = field("元", numeric: true)
  override func viewDidLoad() {
    super.viewDidLoad()
    unit = kind == .food ? "克" : "个"
    if let i = original {
      name.text = i.name
      unit = i.unit
      size.text = String(i.size)
      price.text = String(Double(i.price) / 100)
      per = i.perGuest
      parts = i.parts
    } else if kind == .sushi {
      parts = book.items.filter { $0.name == "饭团" && $0.kind == .food }.map(\.id)
    }
  }
  override func drawPage() {
    add(name)
    if kind != .sushi {
      let units = kind == .food ? ["克", "毫升", "张", "个", "份"] : ["个", "双", "张", "套", "根"]
      let u = UISegmentedControl(items: units)
      u.selectedSegmentIndex = units.firstIndex(of: unit) ?? 0
      u.addAction(
        UIAction { [unowned self, weak u] _ in unit = units[u?.selectedSegmentIndex ?? 0] },
        for: .valueChanged)
      u.isEnabled = original == nil
      add(card(label(kind == .food ? "净含量与单位（自制品按一份填写）" : "每包件数与单位"), size, u))
    }
    add(card(label(kind == .sushi ? "单个定价（元）" : "整包价格（自制品可留空）"), price))
    if kind == .pack {
      add(row(label("每客默认用量"), step(per) { [unowned self] in per = $0 }))
    } else {
      add(label(kind == .sushi ? "选择原材料，制作时再记用量" : "自制食材可勾选原料，按产出计算成本", 17))
      for i in book.items where i.kind == .food && i.id != original?.id {
        let toggle = UISwitch()
        toggle.isOn = parts.contains(i.id)
        toggle.isEnabled = original?.batches.isEmpty ?? true
        toggle.addAction(
          UIAction { [unowned self, weak toggle] _ in
            if toggle?.isOn == true { parts.append(i.id) } else { parts.removeAll { $0 == i.id } }
          }, for: .valueChanged)
        add(row(label(i.name), toggle))
      }
      if original?.batches.isEmpty == false { add(label("已有制作记录，变更配方请新建条目。", 13, coral)) }
    }
    add(button("保存", true) { [unowned self] in save() })
  }
  func save() {
    guard !name.entry.isEmpty,
      !book.items.contains(where: {
        $0.kind == kind && $0.name == name.entry && $0.id != original?.id
      }), size.number > 0.0001, size.number <= 1e7
    else { return alert("检查名称是否重复，以及净含量是否有效") }
    guard kind != .sushi || !parts.isEmpty else { return alert("请先在食材页添加并选中原材料") }
    let yuan = kind == .food && !parts.isEmpty ? 0 : price.number
    guard (0...100000).contains(yuan) else { return alert("请输入有效价格") }
    var i = original ?? Item(kind: kind, name: name.entry, price: 0)
    i.name = name.entry
    i.price = Int((yuan * 100).rounded())
    i.parts = parts
    i.unit = kind == .food && !parts.isEmpty && ["饭团", "米饭"].contains(i.name) ? "份" : unit
    i.size = size.number
    i.perGuest = per
    func reachesSelf(_ key: String) -> Bool {
      key == i.id || book.item(key)?.parts.contains(where: reachesSelf) == true
    }
    guard !parts.contains(where: reachesSelf) else { return alert("食材不能循环引用") }
    if write({ b in
      if let index = b.items.firstIndex(where: { $0.id == i.id }) {
        b.items[index] = i
      } else {
        b.items.append(i)
      }
    }) {
      if original == nil && kind != .pack, let nav = navigationController {
        let detail = Detail()
        detail.key = i.id
        detail.hidesBottomBarWhenPushed = true
        nav.setViewControllers(Array(nav.viewControllers.dropLast()) + [detail], animated: true)
      } else {
        back()
      }
    }
  }
}
class Detail: Page {
  static var pending = Set<URL>()
  var key = ""
  override func drawPage() {
    guard let i = book.item(key) else { return }
    title = i.name
    add(
      card(
        label(i.name, 24),
        label("单位成本  " + (book.cost(key).map { String(format: "¥%.4f", $0 / 100) } ?? "待记录")),
        button("编辑资料") { [unowned self] in
          let p = Editor()
          p.original = i
          p.kind = i.kind
          push(p, "编辑")
        }))
    if i.kind == .pack && i.price == 0 { add(label("还未填写价格。在编辑资料中填入整包价格与件数。", 14, coral)) }
    if !i.parts.isEmpty {
      batches(i)
      add(label("累计制作 \(i.production) \(i.unit)", 19))
      for id in i.parts {
        if let part = book.item(id) {
          add(label(part.name + "    " + decimal(i.average(id)) + " " + part.unit + " / " + i.unit))
        }
      }
    }
    if i.kind != .pack { illustrations(i) }
  }
}
