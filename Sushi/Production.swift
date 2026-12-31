import UIKit

extension Detail {
  func editBatch(_ item: Item, _ index: Int?) {
    let p = Production()
    p.key = item.id
    p.index = index
    push(p, item.name + " · 制作记录")
  }
}

final class Production: Page, UIGestureRecognizerDelegate {
  var key = ""
  var index: Int?
  private let date = UIDatePicker()
  private let count = field("本批产出", numeric: true)
  private var inputs = [String: UITextField]()
  private var defaultPortions = Set<String>()
  private var initial: BatchDraft?
  private var draft: BatchDraft {
    BatchDraft(date: date.date, count: count.entry, amounts: inputs.mapValues { $0.entry })
  }
  private var changed: Bool { initial.map { $0 != draft } ?? false }

  override func viewDidLoad() {
    super.viewDidLoad()
    let swipe = UIPanGestureRecognizer(target: self, action: #selector(swipedBack))
    swipe.delegate = self
    swipe.maximumNumberOfTouches = 1
    view.addGestureRecognizer(swipe)
    navigationController?.interactivePopGestureRecognizer?.require(toFail: swipe)
    #if compiler(>=6.2)
      if #available(iOS 26.0, *) {
        navigationController?.interactiveContentPopGestureRecognizer?.require(toFail: swipe)
      }
    #endif
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch)
    -> Bool
  {
    guard changed else { return false }
    let x = touch.location(in: view).x
    if x < 32 { return true }
    if #available(iOS 26.0, *) {
      var target = touch.view
      while let current = target {
        if current is UIControl { return false }
        target = current.superview
      }
      return true
    }
    return false
  }

  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
    let v = pan.velocity(in: view)
    return v.x > abs(v.y) && changed
  }

  @objc private func swipedBack(_ pan: UIPanGestureRecognizer) {
    guard pan.state == .ended else { return }
    if pan.translation(in: view).x > 40 || pan.velocity(in: view).x > 350 { requestExit() }
  }

  override func accessibilityPerformEscape() -> Bool {
    requestExit()
    return true
  }

  private func requestExit() {
    guard presentedViewController == nil else { return }
    view.endEditing(true)
    guard changed else {
      back()
      return
    }
    let prompt = UIAlertController(title: "制作记录尚未保存", message: "要保存这次修改吗？", preferredStyle: .alert)
    prompt.addAction(
      UIAlertAction(title: "保存并退出", style: .default) { [weak self] _ in
        self?.save()
      })
    prompt.addAction(
      UIAlertAction(title: "放弃修改", style: .destructive) { [weak self] _ in
        self?.back()
      })
    prompt.addAction(UIAlertAction(title: "继续编辑", style: .cancel))
    present(prompt, animated: true)
  }

  // Returning from a cancelled transition must not rebuild or reset the draft.
  override func refresh() {
    if initial == nil { super.refresh() }
  }

  override func drawPage() {
    guard let item = book.item(key) else { return }
    let old = index.map { item.batches[$0] }
    date.date = old?.date ?? Date()
    count.placeholder = "本批产出" + item.unit
    count.text = old.map { String($0.yield) } ?? ""
    add(date, count, label("整批消耗", 20))
    let ingredients =
      old.map { item.matchesRecipe($0) ? item.parts : $0.used.keys.sorted() } ?? item.parts
    for id in ingredients {
      guard let part = book.historicalItem(id) else { continue }
      let isBall =
        item.kind == .sushi && ["饭团", "米饭"].contains(part.name) && ["份", "个"].contains(part.unit)
      if isBall { defaultPortions.insert(id) }
      let f = field(
        isBall ? "留空默认每个一份" : "未使用填 0", old?.used[id].map(editableQuantity) ?? "", numeric: true)
      inputs[id] = f
      add(card(label(part.name + "（" + part.unit + "）"), f))
    }
    initial = draft
    navigationItem.backAction = UIAction { [weak self] _ in self?.requestExit() }
    add(button("保存制作记录", true) { [weak self] in self?.save() })
  }

  private func save() {
    guard let item = book.item(key) else { return }
    guard let n = Int(count.entry), (1...99999).contains(n) else { return alert("填写成品个数") }
    var record = Batch(
      date: date.date, yield: n, used: [:], enabled: index.map { item.batches[$0].enabled } ?? true)
    for (id, f) in inputs {
      let v = f.entry.isEmpty && defaultPortions.contains(id) ? Double(n) : f.number
      guard (0...1e7).contains(v) else { return alert("请检查每项用量") }
      record.used[id] = v
    }
    if write({ db in
      guard let k = db.items.firstIndex(where: { $0.id == key }) else { return }
      if let index {
        db.items[k].batches[index] = record
      } else {
        db.items[k].batches.append(record)
      }
    }) {
      back()
    }
  }
}
