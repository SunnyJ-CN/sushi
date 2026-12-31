import UIKit

extension Detail {
  func batches(_ i: Item) {
    add(button("＋ 记一批", true) { [unowned self] in editBatch(i, nil) })
    for index in i.batches.indices.reversed() {
      let b = i.batches[index]
      let text = b.used.keys.sorted().compactMap { key in
        book.item(key).map { $0.name + " " + decimal(b.used[key] ?? 0) + $0.unit }
      }.joined(separator: "　")
      add(
        card(
          label(
            b.date.formatted(date: .abbreviated, time: .omitted) + "   " + String(b.yield) + i.unit,
            17), label(text),
          row(
            button("修正") { [unowned self] in editBatch(i, index) },
            button(b.enabled ? "排除样本" : "恢复样本") { [unowned self] in
              if write({ db in
                if let k = db.items.firstIndex(where: { $0.id == key }) {
                  db.items[k].batches[index].enabled.toggle()
                }
              }) {
                refresh()
              }
            })))
    }
  }
  func editBatch(_ item: Item, _ index: Int?) {
    let p = Production()
    p.key = item.id
    p.index = index
    push(p, item.name + " · 制作记录")
  }
}
class Production: Page {
  var key = ""
  var index: Int?
  override func drawPage() {
    guard let item = book.item(key) else { return }
    let old = index.map { item.batches[$0] }
    let date = UIDatePicker()
    date.date = old?.date ?? Date()
    let count = field("本批产出" + item.unit, old.map { String($0.yield) } ?? "", numeric: true)
    add(date, count, label("整批消耗", 20))
    var inputs = [String: UITextField]()
    let ingredients = old.map { item.matchesRecipe($0) ? item.parts : $0.used.keys.sorted() } ?? item.parts
    for id in ingredients {
      guard let part = book.item(id) else { continue }
      let isBall =
        item.kind == .sushi && ["饭团", "米饭"].contains(part.name) && ["份", "个"].contains(part.unit)
      let f = field(
        isBall ? "留空默认每个一份" : "未使用填 0", old?.used[id].map { String($0) } ?? "", numeric: true)
      inputs[id] = f
      add(card(label(part.name + "（" + part.unit + "）"), f))
    }
    add(
      button("保存制作记录", true) { [unowned self] in
        guard let n = Int(count.entry), (1...99999).contains(n) else { return alert("填写成品个数") }
        var record = Batch(date: date.date, yield: n, used: [:], enabled: old?.enabled ?? true)
        for (id, f) in inputs {
          let v = f.entry.isEmpty && f.placeholder == "留空默认每个一份" ? Double(n) : f.number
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
      })
  }
}
