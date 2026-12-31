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
for item in b.items where item.kind != .pack {
  assert(b.cost(item.id) != nil)
  for art in (item.kind == .food ? [Artwork.ingredient] : [.sticker, .tray]) {
    let name = art.bundledName(for: item.name)!
    assert(
      FileManager.default.fileExists(
        atPath: "Sushi/Assets.xcassets/" + name + ".imageset/" + name + ".png"))
  }
}
print("通过：五种口味、全部离线素材、原料引用")
var weighted = sushi[0]
var second = weighted.batches[0].used
second[weighted.parts.last!] = 140
weighted.batches.append(Batch(yield: 20, used: second))
assert(weighted.average(weighted.parts.last!) == 8)
let packs = b.items.filter { $0.kind == .pack }
assert(Set(packs.map(\.name)) == Set(["盒子", "竹签", "筷子", "袋子"]))
var shift = Shift(
  loads: [
    Load(id: a, name: "肉松", count: 40, price: 500, cost: b.cost(a)),
    Load(id: c, name: "蟹柳", count: 20, price: 600, cost: 250),
  ], supplies: packs)
do {
  var session = shift
  var order = session.order(editing: nil)
  assert(packs.allSatisfy { order.packs[$0.id] == $0.perGuest })
  order.packs[packs[0].id] = 3
  session.record(order, editing: nil)
  let time = session.sales[0].time
  assert(session.guests == 1 && session.sales[0].loose == 0 && session.logged(a) == 0)
  var revised = session.order(editing: 0)
  revised.pieces = [a: 2, c: 1]
  revised.prices[a] = 450
  session.record(revised, editing: 0)
  assert(session.guests == 1 && session.sales[0].time == time && session.sales[0].total == 1500)
  assert(
    session.available(editing: nil)[0].count == 38 && session.available(editing: 0)[0].count == 40)
  assert(session.order(editing: 0).packs[packs[0].id] == 3)
  let next = session.order(editing: nil)
  assert(next.prices[a] == 500 && next.packs[packs[0].id] == packs[0].perGuest)
}
print("通过：一单一客、仅记客后补录、编辑库存与时间、本单耗材和折价独立")
do {
  var session = shift
  session.loads[0].count = 2
  session.loads[1].count = 1
  var order = session.order(editing: nil)
  order.pieces = [a: 2, c: 1]
  order.prices[a] = 450
  order.manualTotal = 1234
  session.record(order, editing: nil)
  session.prepare()
  assert(order.subtotal == 1500 && session.revenue == 1234 && session.problem == nil)
  assert(session.amount(session.loads[0]) == 740 && session.amount(session.loads[1]) == 494)
  let saved = try JSONDecoder().decode(Shift.self, from: JSONEncoder().encode(session))
  let report = Report([saved])
  assert(report.revenue == 1234 && report.products.values.reduce(0) { $0 + $1.amount } == 1234)
  assert(report.profit == 1234 - 650 - saved.packCost)
  for price in [0, 1, 1501] {
    order.manualTotal = price
    session.record(order, editing: 0)
    assert(session.revenue == price)
  }
  order.manualTotal = nil
  session.record(order, editing: 0)
  assert(session.revenue == 1500)
  order.prices = [a: 0, c: 0]
  order.manualTotal = 100
  assert(order.adjustment(for: a, in: session.loads) == 67)
  assert(order.adjustment(for: c, in: session.loads) == 33)
  assert(Sale.parseTotal("12.01") == 1201 && Sale.parseTotal("5,5") == 550)
  assert(Sale.parseTotal("-1") == nil && Sale.parseTotal("1.009") == nil)
}
print("通过：整单调价、分摊尾差、收摊与看板金额、零元与恢复自动计价")
do {
  var session = shift
  let pack = packs[0].id
  var guest = session.order(editing: nil)
  guest.packs[pack] = 2
  session.record(guest, editing: nil)
  let original = session.packCost
  var order = session.order(editing: nil)
  order.pieces = [a: 3, c: 2]
  order.packs[pack] = 4
  order.manualTotal = 1200
  session.record(order, editing: nil)
  session.record(guest, editing: nil)
  assert(session.consumed(pack) == 8 && session.logged(a) == 3)
  session.sales.remove(at: 1)
  assert(session.guests == 2 && session.consumed(pack) == 4)
  assert(session.available(editing: nil).map(\.count) == [40, 20])
  assert(session.sales.allSatisfy { $0.total == 0 })
  session.sales.removeFirst()
  assert(session.packCost == original && session.consumed(pack) == 2)
  session.sales.removeLast()
  assert(session.packCost == 0 && session.guests == 0)
}
print("通过：删除中间流水、仅记客单和最后一单后恢复寿司余量、耗材和客数")
do {
  var session = shift
  session.prepare()
  assert(session.revenue == 0 && Report([session]).waste == 60)
  var order = session.order(editing: nil)
  session.record(order, editing: nil)
  order.pieces = [a: 3, c: 2]
  order.lineTotals = [a: 1001]
  session.record(order, editing: nil)
  session.prepare()
  assert(session.revenue == 2201 && session.guests == 2 && session.problem == nil)
  assert(session.amount(session.loads[0]) == 1001 && session.amount(session.loads[1]) == 1200)
  assert(session.sheet[a]?.discounted == 3 && session.sheet[c]?.discounted == 0)
  let report = Report([session])
  assert(report.sold == 5 && report.waste == 55 && report.discounted == 3)
  assert(report.products[a]?.amount == 1001 && report.products[c]?.amount == 1200)
  let saved = try JSONDecoder().decode(Shift.self, from: JSONEncoder().encode(session))
  assert(saved.revenue == 2201 && saved.order(editing: 1).lineTotals?[a] == 1001)
  order.lineTotals = [c: 0]
  session.record(order, editing: 1)
  session.prepare()
  assert(session.revenue == 1500 && session.sheet[c]?.discounted == 2)
  assert(session.sheet[a]?.discounted == 0)
  session.sales.removeLast()
  session.prepare()
  assert(session.revenue == 0 && Report([session]).waste == 60)
}
print("通过：按口味修改小计、非整除折价、零元、仅记客、未售余量和删除后重算")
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
shift.prepare()
assert(shift.sheet[a]?.discounted == 4)
assert(shift.sold(shift.loads[0]) == 24 && shift.sold(shift.loads[1]) == 8)
assert(shift.revenue == shift.sales.reduce(0) { $0 + $1.total })
assert(Report([shift]).waste == 28)
shift.end = Date()
// Legacy records can include sales that were never entered as individual orders.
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

for art in Artwork.allCases {
  assert(art.asset(for: "待配图") == Artwork.placeholder)
}
assert(Artwork.icon(for: .pack).asset(for: "餐盒") == "pack-box")
assert(Artwork.icon(for: .sushi).asset(for: "肉松寿司") == "sticker-floss")
assert(Artwork.icon(for: .food).asset(for: "饭团") == "ingredient-ball")
assert(Artwork.tray.asset(for: "海草寿司") == "tray-wakame")
assert(FileManager.default.fileExists(atPath: "Sushi/Assets.xcassets/mystery.imageset/mystery.png"))
print("通过：三类档案和摆盘的内置配图与默认图")

var revised = sushi[0]
let originalBatch = revised.batches[0]
assert(revised.parts.compactMap { b.portionCost($0, in: revised) }.reduce(0,+) == b.cost(revised.id))
let crab = sushi[1].parts.last!
revised.parts.append(crab)
assert(revised.production == 0 && b.portionCost(crab, in: revised) == nil)
var revisedUsage = originalBatch.used
revisedUsage[crab] = 50
revised.batches.append(Batch(yield: 10, used: revisedUsage))
assert(revised.production == 10 && revised.average(crab) == 5)
assert(b.portionCost(crab, in: revised) == 45)
revised.parts.removeAll { $0 == crab }
assert(revised.production == originalBatch.yield && revised.batches.count == 2)
print("通过：配方分项成本、增减原料与历史样本隔离")

var edits = b
let index = edits.items.firstIndex { $0.id == revised.id }!
edits.items[index].parts.append(crab)
assert(edits.cost(revised.id) == nil)
edits.items[index].batches.append(Batch(yield: 10, used: revisedUsage))
let reopened = try JSONDecoder().decode(Book.self, from: JSONEncoder().encode(edits))
assert(reopened.cost(revised.id) == 245)
assert(reopened.items[index].batches.first?.used == originalBatch.used)
edits.items[index].batches[1].enabled = false
assert(edits.cost(revised.id) == nil)
print("通过：修改配方后的存取、旧记录保留与缺样本成本")

var deleted = b
deleted.shifts = [copy]
let removed = deleted.item(sushi[0].parts.last!)!
deleted.deleteItem(removed)
assert(deleted.item(removed.id) == nil && deleted.historicalItem(removed.id)?.name == removed.name)
assert(deleted.cost(a) == nil && deleted.cost(c) == 150)
deleted.deleteItem(sushi[0])
deleted.deleteItem(packs[0])
assert(deleted.items.count == b.items.count-3 && deleted.shifts[0].profit == 13800)
print("通过：调试档案删除、关联配方与历史营业快照")

for art in Artwork.allCases {
  let keys = art.sections.flatMap { $0.1.map(\.key) }
  assert(keys.count == (art == .tray ? 5 : 18))
  assert(Set(keys).count == keys.count)
  for key in keys {
    assert(key.hasPrefix("tray-") == (art == .tray))
    assert(FileManager.default.fileExists(atPath:"Sushi/Assets.xcassets/"+key+".imageset/"+key+".png"))
  }
}
var decorated = sushi[0]
decorated.artwork = ["sticker":"sticker-crab","tray":"tray-egg"]
let persisted = try JSONDecoder().decode(Item.self, from: JSONEncoder().encode(decorated))
assert(persisted.artwork == decorated.artwork)
print("通过：内置图库资源、俯视图筛选和配图选择持久化")

var timeline = sushi[0]
let earlier = Date(timeIntervalSince1970: 1_700_000_000)
let later = earlier.addingTimeInterval(3600)
timeline.batches = [
  Batch(date: later, yield: 10, used: originalBatch.used),
  Batch(date: earlier, yield: 20, used: second),
  Batch(date: later, yield: 5, used: originalBatch.used),
]
assert(timeline.historyIndices == [2, 0, 1])
let firstRow = timeline.historyIndices[0]
timeline.batches[firstRow].yield = 6
assert(timeline.production == 36)
timeline.batches.remove(at: timeline.historyIndices[1])
assert(timeline.batches.map(\.yield) == [20, 6])
assert(timeline.production == 26 && timeline.average(timeline.parts.last!) == (140.0 + 100.0) / 26)
timeline.batches.removeAll()
assert(b.portionCost(timeline.parts[0], in: timeline) == nil)
print("通过：制作记录倒序、同时间排序、编辑删除与用量重算")

assert(editableQuantity(0.0) == "0" && editableQuantity(100.0) == "100")
assert(editableQuantity(0.50) == "0.5" && editableQuantity(12.05) == "12.05")
assert(Double(editableQuantity(123.456789)) == 123.456789)
print("通过：编辑用量时省略整数尾缀并保留小数精度")

let originalDraft = BatchDraft(date: earlier, count: "10", amounts: ["rice":"2.5"])
assert(originalDraft == BatchDraft(date: earlier, count: "10", amounts: ["rice":"2.5"]))
assert(originalDraft != BatchDraft(date: later, count: "10", amounts: ["rice":"2.5"]))
assert(originalDraft != BatchDraft(date: earlier, count: "11", amounts: ["rice":"2.5"]))
assert(originalDraft != BatchDraft(date: earlier, count: "10", amounts: ["rice":""]))
assert(BatchDraft(date: earlier, count: "", amounts: ["rice":""]) != BatchDraft(date: earlier, count: "", amounts: ["rice":"0"]))
print("通过：制作记录日期、产量、用量、清空与还原的未保存判断")

let blankItem = ItemDraft(name: "", price: "", size: "1", unit: "个", perGuest: 1,
  parts: ["ball"], artwork: [:])
let existingItem = ItemDraft(name: "肉松寿司", price: "5", size: "1", unit: "个", perGuest: 1,
  parts: ["ball", "floss"], artwork: ["tray": "tray-floss"])
for baseline in [blankItem, existingItem] {
  let changes: [(inout ItemDraft) -> Void] = [
    { $0.name += "新" }, { $0.price = "5.5" }, { $0.size = "10" }, { $0.unit = "克" },
    { $0.perGuest = 0 }, { $0.parts.append("nori") }, { $0.parts.removeLast() },
    { $0.artwork["tray"] = "tray-roe" }, { $0.artwork["sticker"] = "sticker-egg" },
  ]
  for change in changes {
    var edited = baseline
    change(&edited)
    assert(edited != baseline)
  }
  var reverted = baseline
  reverted.parts.append("nori")
  reverted.parts.removeLast()
  reverted.artwork["tray"] = "tray-roe"
  reverted.artwork["tray"] = baseline.artwork["tray"]
  assert(reverted == baseline)
}
print("通过：档案新增与编辑的文字、价格、净含量、单位、每客用量、配方和配图变更及还原")
