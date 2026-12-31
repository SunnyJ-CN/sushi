for width in [292.0, 347, 402] {
  let m = Layout(width: width)
  assert(m.pitch - m.unit < m.unit / 4 && m.vertical - m.unit * 1.8 < m.unit / 4)
  assert(m.rect(9).maxX <= width - 5.999 && m.rect(10).minX == m.rect(0).minX)
  assert(
    m.height(10) == m.height(1) && m.height(11) > m.height(10) && m.height(10001) > m.height(10000))
  func center(_ i: Int) -> CGPoint {
    let r = m.rect(i)
    return CGPoint(x: r.midX, y: r.midY)
  }
  var selected = Set<Int>()
  var gesture = Stroke()
  gesture.apply(from: center(0), to: center(9), layout: m, total: 14, selected: &selected)
  gesture.apply(from: center(9), to: center(0), layout: m, total: 14, selected: &selected)
  assert(selected == Set(0...9))
  gesture = Stroke()
  gesture.apply(from: center(4), to: center(9), layout: m, total: 14, selected: &selected)
  assert(selected == Set(0...3))
  gesture = Stroke()
  gesture.apply(from: center(10), to: center(19), layout: m, total: 14, selected: &selected)
  assert(selected == Set([0, 1, 2, 3, 10, 11, 12, 13]))
}
print("通过：紧密十列、跨行、快速滑选、折返、反选与空位")
let b = Book.sample()
let sushi = b.items.filter { $0.kind == .sushi }
let a = sushi[0].id
let c = sushi[1].id
assert(b.cost(a) == 200 && b.cost(c) == 150)
assert(sushi.map(\.name) == ["肉松寿司", "蟹柳寿司", "海草寿司", "鲱鱼籽寿司", "玉子烧寿司"])
assert(!b.missingExamples)
var oldBook = Book.starter()
let existing = Item(kind: .food, name: "肉松", unit: "克", size: 100, price: 1100)
oldBook.items.append(existing)
try oldBook.addExamples()
try oldBook.addExamples()
assert(oldBook.items.count == b.items.count)
assert(oldBook.items.first { $0.name == "肉松寿司" }!.parts.contains(existing.id))
assert(oldBook.item(existing.id)?.price == 1100)
for item in b.items where item.kind != .pack {
  assert(b.cost(item.id) != nil)
  for art in (item.kind == .food ? [Artwork.ingredient] : [.sticker, .tray]) {
    let name = art.bundledName(for: item.name)!
    assert(
      FileManager.default.fileExists(
        atPath: "Sushi/Assets.xcassets/" + name + ".imageset/" + name + ".png"))
  }
}
print("通过：五种口味、全部离线素材、重复导入与原料引用")
var weighted = sushi[0]
weighted.batches.append(Batch(yield: 20, used: [weighted.parts.last!: 140]))
assert(weighted.average(weighted.parts.last!) == 8)
let packs = b.items.filter { $0.kind == .pack }
assert(Set(Book.starter().items.map(\.name)) == Set(["盒子", "竹签", "筷子", "袋子"]))
var shift = Shift(
  loads: [
    Load(id: a, name: "肉松", count: 40, price: 500, cost: b.cost(a)),
    Load(id: c, name: "蟹柳", count: 20, price: 600, cost: 250),
  ], supplies: packs)
for j in 0..<20 {
  var s = Sale()
  for p in packs { s.packs[p.id] = p.perGuest }
  if j < 12 {
    s.pieces = [a: 2]
    if j < 8 { s.pieces[c] = 1 }
    s.prices = [a: j < 2 ? 400 : 500, c: 600]
  }
  shift.sales.append(s)
}
shift.end = Date()
shift.prepare()
assert(shift.sheet[a]?.discounted == 4)
shift.sheet[a] = Tally(waste: 4, discounts: ["400": 6])
shift.sheet[c] = Tally(waste: 2, discounts: ["500": 4])
assert(shift.problem == nil && shift.guests == 20)
let r = Report([shift])
assert(r.revenue == 27800 && r.profit == 13800 && shift.packCost == 1000)
assert(r.sold == 54 && r.known == 32 && r.discounted == 10 && r.waste == 6)
assert(r.products[a]?.amount == 17400 && r.products[c]?.amount == 10400)
let copy = try JSONDecoder().decode(Shift.self, from: JSONEncoder().encode(shift))
assert(copy.revenue == 27800)
shift.sales[0].packs[packs[2].id] = 2
assert(shift.packCost == 1006)
shift.supplies[0].price = 0
assert(shift.profit == nil)
shift.sheet[a]?.discounts = ["400": 3]
assert(shift.problem != nil)
shift.sheet[a]?.discounts = ["400": 20]
assert(shift.problem != nil)
shift.sheet[a]?.waste = 30
assert(shift.problem != nil)
print("通过：加权成本、混合销售、耗材、报废与折价冲突、持久化和时段统计")
let req = try Bailian.request(
  prompt: Artwork.tray.prompt("肉松", materials: ["饭团", "海苔"]), key: "dummy")
let payload = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String: Any]
assert(payload["model"] as? String == "z-image-turbo")
assert((payload["parameters"] as? [String: Any])?["prompt_extend"] as? Bool == false)
let url = try Bailian.imageURL(
  Data(
    #"{"output":{"choices":[{"message":{"content":[{"text":"x"},{"image":"https://example.com/a.png"}]}}]}}"#
      .utf8), status: 200)
assert(url.path == "/a.png")
assert((try? Bailian.imageURL(Data("{}".utf8), status: 401)) == nil)
print("通过：百炼请求及模拟响应，未访问付费服务")

assert(money(0) == "¥0" && money(500) == "¥5" && money(550) == "¥5.5")
assert(money(505) == "¥5.05" && money(-150) == "¥-1.5" && money(1234567) == "¥12345.67")
assert(yuan(3.50, precision: 4) == "0.035" && yuan(1.25, precision: 4) == "0.0125")
print("通过：价格省略末尾零并保留有效小数")

let supplyIcons = Set(packs.compactMap { Artwork.supplyName($0.name) })
assert(supplyIcons.count == 4)
for name in supplyIcons {
  assert(FileManager.default.fileExists(atPath: "Sushi/Assets.xcassets/"+name+".imageset/"+name+".png"))
}
print("通过：四种预置耗材分别匹配独立的离线图标")
