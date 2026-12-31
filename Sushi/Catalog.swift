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
  override var hidesNavigationBar: Bool { true }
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
    let create = UIButton(type: .custom)
    create.setImage(UIImage(named: "catalog-add"), for: .normal)
    create.accessibilityLabel = "添加" + kind.rawValue
    NSLayoutConstraint.activate([
      create.widthAnchor.constraint(equalToConstant: 44),
      create.heightAnchor.constraint(equalToConstant: 44),
    ])
    create.addAction(
      UIAction { [weak self] _ in
        guard let self else { return }
        let editor = Editor()
        editor.kind = self.kind
        self.push(editor, "添加" + self.kind.rawValue)
      }, for: .touchUpInside)
    add(row(label(kind.rawValue + "手帐", 24), create), query, results)
    if kind == .sushi {
      add(label("内置五款军舰寿司使用示例售价与用量，正式出摊前请按实际情况调整。", 13))
      if book.missingExamples {
        add(
          button("补入缺少的示例寿司和食材") { [unowned self] in
            var next = book
            do {
              try next.addExamples()
              if write({ $0 = next }) { refresh() }
            } catch { alert(error.localizedDescription) }
          })
      }
    }
    filter()
  }
  func filter() {
    results.arrangedSubviews.forEach { $0.removeFromSuperview() }
    for i in book.items
    where i.kind == kind
      && (query.entry.isEmpty || i.name.localizedCaseInsensitiveContains(query.entry))
    {
      let price = book.cost(i.id).map { "¥" + yuan($0, precision: 3) } ?? "待记录"
      let info =
        kind == .sushi
        ? "售价 " + money(i.price) + "    成本 " + price
        : price + " / " + i.unit + (kind == .pack ? "    每客 ×\(i.perGuest)" : "")
      let cell = CatalogCell(item: i, info: info)
      cell.addAction(
        UIAction { [weak self] _ in
          let p = Detail()
          p.key = i.id
          self?.push(p, i.name)
        }, for: .touchUpInside)
      results.addArrangedSubview(cell)
    }
  }
}

private final class CatalogCell: UIControl {
  override var isHighlighted: Bool {
    didSet { alpha = isHighlighted ? 0.65 : 1 }
  }

  init(item: Item, info: String) {
    super.init(frame: .zero)
    let text = UIStackView(arrangedSubviews: [label(item.name, 18), label(info, 14)])
    text.axis = .vertical
    text.spacing = 4
    text.setContentHuggingPriority(.defaultLow, for: .horizontal)
    let arrow = UIImageView(
      image: UIImage(
        systemName: "chevron.right",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)))
    arrow.tintColor = green.withAlphaComponent(0.45)
    arrow.setContentHuggingPriority(.required, for: .horizontal)
    let icon = thumbnail(item)
    icon.setContentHuggingPriority(.required, for: .horizontal)
    let line = row(icon, text, arrow)
    line.spacing = 12
    let content = card(line)
    content.layoutMargins = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
    content.isUserInteractionEnabled = false
    content.translatesAutoresizingMaskIntoConstraints = false
    addSubview(content)
    NSLayoutConstraint.activate([
      content.leadingAnchor.constraint(equalTo: leadingAnchor),
      content.trailingAnchor.constraint(equalTo: trailingAnchor),
      content.topAnchor.constraint(equalTo: topAnchor),
      content.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
    isAccessibilityElement = true
    accessibilityTraits = .button
    accessibilityLabel = item.name
    accessibilityValue = info
    accessibilityHint = "打开详情"
  }

  required init?(coder: NSCoder) { fatalError() }
}

class Editor: Page {
  var selectedArtwork: Artwork?
  var draftImages = [Artwork: Data]()
  let newID = UUID().uuidString
  var itemID: String { original?.id ?? newID }
  var importing = false
  var onCreated: ((Item) -> Void)?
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
      price.text = yuan(Double(i.price))
      per = i.perGuest
      parts = i.parts
    } else if kind == .sushi {
      parts = book.items.filter { $0.name == "饭团" && $0.kind == .food }.map(\.id)
    }
  }
  override func drawPage() {
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      systemItem: .save, primaryAction: UIAction { [weak self] _ in self?.save() })
    navigationItem.rightBarButtonItem?.isEnabled = !importing
    if kind == .sushi {
      add(card(row(label("名称", 16), name), row(label("定价", 16), price, label("元 / 个", 14))))
      recipeEditor()
      illustrations()
      return
    }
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
    add(card(label(kind == .pack ? "整包价格（元）" : "整包价格（自制品可留空）"), price))
    if kind == .pack {
      add(row(label("每客默认用量"), step(per) { [unowned self] in per = $0 }))
    } else {
      recipeEditor()
    }
    illustrations()
  }
  func save() {
    guard !name.entry.isEmpty,
      !book.items.contains(where: {
        $0.kind == kind && $0.name == name.entry && $0.id != original?.id
      }), size.number > 0.0001, size.number <= 1e7
    else { return alert("检查名称是否重复，以及净含量是否有效") }
    guard kind != .sushi || !parts.isEmpty else { return alert("点配方旁的加号，至少添加一种原料") }
    let yuan = kind == .food && !parts.isEmpty ? 0 : price.number
    guard (0...100000).contains(yuan) else { return alert("请输入有效价格") }
    var i = original ?? Item(id: newID, kind: kind, name: name.entry, price: 0)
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
    guard saveArtwork() else { return }
    if write({ b in
      if let index = b.items.firstIndex(where: { $0.id == i.id }) {
        b.items[index] = i
      } else {
        b.items.append(i)
      }
    }) {
      if let onCreated {
        onCreated(i)
        back()
      } else if original == nil && kind != .pack, let nav = navigationController {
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
  var key = ""
  override func drawPage() {
    guard let i = book.item(key) else { return }
    title = i.name
    add(
      card(
        label(i.name, 24),
        label("单位成本  " + (book.cost(key).map { "¥" + yuan($0, precision: 4) } ?? "待记录")),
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
  }
}
