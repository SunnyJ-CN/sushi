let sandbox = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
try FileManager.default.createDirectory(at: sandbox, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: sandbox) }
let legacy = sandbox.appending(path: "journal.json")
try Data("legacy".utf8).write(to: legacy)
let first = Journal(directory: sandbox)
assert(!first.unreadable && first.book.active == nil && first.book.shifts.isEmpty)
#if DEBUG
  assert(first.book.items.count == 18)
  assert(first.book.items.filter { $0.kind == .sushi }.count == 5)
#else
  assert(first.book.items.isEmpty)
#endif
let restored = Journal(directory: sandbox)
assert(first.book.items.map(\.id) == restored.book.items.map(\.id))
var edited = first.book
edited.items.append(Item(kind: .pack, name: "纸巾", price: 3))
try first.save(edited)
assert(Journal(directory: sandbox).book.items.last?.name == "纸巾")
try first.save(Book())
assert(Journal(directory: sandbox).book.items.isEmpty)
let fresh = sandbox.appending(path: "reinstall")
try FileManager.default.createDirectory(at: fresh, withIntermediateDirectories: true)
assert(Journal(directory: fresh).book.items.count == restored.book.items.count)
let untouched = try Data(contentsOf: legacy)
assert(untouched == Data("legacy".utf8))
print("通过：首次启动、持久化、清空、重装及旧数据隔离，初始条数", restored.book.items.count)
let now = Date(timeIntervalSince1970: 1_800_000_000)
var testShift = Shift()
#if DEBUG
  for delta in [-86400.0, 86400.0] {
    testShift.simulateStart(now.addingTimeInterval(delta), place: "测试街", now: now)
    let saved = try JSONDecoder().decode(Shift.self, from: JSONEncoder().encode(testShift))
    assert(
      saved.place == "测试街"
        && saved.timestamp(now: now.addingTimeInterval(3600))
          == saved.start.addingTimeInterval(3600)
    )
  }
#else
  assert(testShift.timestamp(now: now) == now)
#endif

#if !DEBUG
  testShift.position = Shift.Position(latitude: 31.25, longitude: 121.5, accuracy: 12)
  testShift.place = "测试摊位"
  var production = Book()
  production.active = testShift
  try first.save(production)
  let location = Journal(directory: sandbox).book.active
  assert(location?.position?.coordinates == "31.25000, 121.50000")
  assert(location?.position?.accuracy == 12 && location?.place == testShift.place)
  assert(location?.start == testShift.start)
  print("通过：正式场次的定位坐标、精度、地名和时间持久化")
#endif

#if !DEBUG
  let fix = Shift.Position(latitude: 31.25, longitude: 121.5, accuracy: 12)
  let market = Shift.venueName(city: "上海市", district: "虹口区", street: "测试路",
    number: "8号", point: "河畔夜市", name: "测试路8号")
  assert(market == "虹口区 · 河畔夜市")
  assert(Shift.venueName(city: "上海市", district: "虹口区", street: "测试路",
    number: "8号", point: nil, name: fix.coordinates) == "虹口区 · 测试路8号")
  assert(Shift.venueName(city: nil, district: nil, street: nil, number: nil, point: nil,
    name: fix.coordinates) == nil)
  var ledger = Book(active: Shift())
  let id = ledger.active!.id
  ledger.active?.record(Sale(), editing: nil)
  let checkout = ledger.active!
  assert(ledger.setLocation(for: id, position: fix, place: market))
  assert(ledger.active?.guests == 1)
  ledger.archive(checkout)
  assert(ledger.shifts.first?.venue == market)
  ledger.active = Shift()
  let newID = ledger.active?.id
  assert(ledger.setLocation(for: id, position: fix, place: "河畔夜市东门"))
  assert(ledger.shifts.first?.venue == "河畔夜市东门")
  assert(ledger.active?.id == newID && ledger.active?.position == nil)
  assert(!ledger.setLocation(for: "unknown", position: fix, place: market))
  ledger.active?.position = fix
  ledger.active?.place = fix.coordinates
  assert(ledger.active?.venue == "地点待解析")
  print("通过：地名与街道回退、旧坐标隐藏、定位回写保留订单、跨场次隔离")
#endif
