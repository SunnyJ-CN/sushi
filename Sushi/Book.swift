import Foundation

typealias Counts = [String: Int]
func yuan(_ cents: Double, precision: Int = 2) -> String {
  (cents / 100).formatted(
    .number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(
      .fractionLength(0...precision)))
}
func money(_ x: Int) -> String { "¥" + yuan(Double(x)) }
func decimal(_ x: Double) -> String { String(format: "%.4g", x) }
func editableQuantity(_ value: Double) -> String {
  if let whole = Int(exactly: value) { return String(whole) }
  return String(value)
}
enum Kind: String, Codable {
  case sushi = "寿司"
  case food = "食材"
  case pack = "耗材"
}
struct Batch: Codable {
  var date = Date()
  var yield: Int
  var used: [String: Double]
  var enabled = true
}
struct Item: Codable {
  var id = UUID().uuidString
  var kind: Kind
  var name: String
  var unit = "个"
  var size: Double = 1
  var price: Int
  var parts: [String] = []
  var batches: [Batch] = []
  var perGuest = 1
  var artwork: [String: String]?
  var historyIndices: [Int] {
    batches.indices.sorted {
      let left = batches[$0].date
      let right = batches[$1].date
      return left == right ? $0 > $1 : left > right
    }
  }
  func matchesRecipe(_ batch: Batch) -> Bool {
    Set(batch.used.keys) == Set(parts)
  }
  var samples: [Batch] { batches.filter { $0.enabled && matchesRecipe($0) } }
  var production: Int { samples.reduce(0) { $0 + $1.yield } }
  func average(_ key: String) -> Double {
    samples.reduce(0.0) { $0 + ($1.used[key] ?? 0) } / Double(max(1, production))
  }
}
struct Load: Codable {
  var id: String
  var name: String
  var count: Int
  var price: Int
  var cost: Double?
}
struct Sale: Codable, Equatable {
  var time = Date()
  fileprivate(set) var guests = 1
  var pieces: Counts = [:]
  var prices: Counts = [:]
  var packs: Counts = [:]
  fileprivate(set) var loose = 0
  var quantity: Int { pieces.values.reduce(0, +) }
  var lineTotals: Counts?
  var manualTotal: Int?
  var total: Int { manualTotal ?? subtotal }
  func lineTotal(_ id: String) -> Int {
    guard let count = pieces[id], count > 0 else { return 0 }
    return lineTotals?[id] ?? count * prices[id, default: 0]
  }
  var subtotal: Int { pieces.keys.reduce(0) { $0 + lineTotal($1) } }
  func received(_ id: String, in loads: [Load]) -> Int {
    lineTotal(id) + adjustment(for: id, in: loads)
  }

  // Round cumulative shares so the last flavor absorbs any fractional cent.
  func adjustment(for id: String, in loads: [Load]) -> Int {
    guard let manualTotal, pieces[id] != nil else { return 0 }
    let base = subtotal
    let denominator = base == 0 ? quantity : base
    guard denominator > 0 else { return 0 }
    func share(_ weight: Int) -> Int {
      Int((Double(manualTotal) * Double(weight) / Double(denominator)).rounded())
    }
    var previous = 0
    for load in loads {
      guard let count = pieces[load.id] else { continue }
      let amount = lineTotal(load.id)
      let next = previous + (base == 0 ? count : amount)
      if load.id == id { return share(next) - share(previous) - amount }
      previous = next
    }
    return 0
  }

  static func parseTotal(_ text: String) -> Int? {
    let parts = text.replacingOccurrences(of: ",", with: ".").split(
      separator: ".", omittingEmptySubsequences: false)
    guard parts.count <= 2, let whole = parts.first, !whole.isEmpty,
      parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }),
      let yuan = Int(whole), yuan <= 99_999_999
    else { return nil }
    let fraction = parts.count == 2 ? String(parts[1]) : ""
    guard fraction.count <= 2 else { return nil }
    return yuan * 100 + (Int((fraction + "00").prefix(2)) ?? 0)
  }
}
struct Tally: Codable {
  var waste = 0, other = 0
  var discounts: Counts = [:]
  // Older ledgers stored manually counted discount bands instead.
  var discountedFromSales: Int?
  var discounted: Int { discountedFromSales ?? discounts.values.reduce(0, +) }
  var unsold: Int { waste + other }
}
struct Restock: Codable {
  var time = Date()
  var counts: Counts
}
struct Shift: Codable {
  var restocks: [Restock] = []
  var id = UUID().uuidString
  var start = Date()
  #if DEBUG
    var clockOffset: TimeInterval?
    mutating func simulateStart(_ date: Date, place: String, now: Date = Date()) {
      start = date
      self.place = place
      clockOffset = date.timeIntervalSince(now)
    }
  #endif
  func timestamp(now: Date = Date()) -> Date {
    #if DEBUG
      return now.addingTimeInterval(clockOffset ?? 0)
    #else
      return now
    #endif
  }
  var end: Date?
  struct Position: Codable {
    let latitude: Double
    let longitude: Double
    let accuracy: Double
    var coordinates: String { String(format: "%.5f, %.5f", latitude, longitude) }
  }
  static func venueName(
    city: String?, district: String?, street: String?, number: String?,
    point: String?, name: String?
  ) -> String? {
    func clean(_ value: String?) -> String? {
      guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines),
        text.contains(where: { $0.isLetter })
      else { return nil }
      return text
    }
    let road = clean(street).map { street in
      guard let number, !street.hasSuffix(number) else { return street }
      return street + number
    }
    let area = clean(district) ?? clean(city)
    let specific = clean(name).flatMap { $0 == area || $0 == city || $0 == street ? nil : $0 }
    let detail = clean(point) ?? specific ?? road ?? clean(name)
    guard let detail else { return area }
    guard let area, !detail.contains(area), !area.contains(detail) else { return detail }
    return area + " · " + detail
  }
  var venue: String {
    if place.isEmpty || place == position?.coordinates {
      return position == nil ? "未定位" : "地点待解析"
    }
    return place
  }
  func openingInfo(pending: Bool = false) -> String {
    let time = start.formatted(date: .omitted, time: .shortened) + " 开摊"
    return time + "  ·  " + (pending ? "正在获取地点…" : venue)
  }
  var position: Position?
  var place = ""
  var weather = ""
  var loads: [Load] = []
  var supplies: [Item] = []
  var sales: [Sale] = []
  var sheet: [String: Tally] = [:]
  var note = ""
  var guests: Int { sales.reduce(0) { $0 + $1.guests } }
  func logged(_ id: String) -> Int { sales.reduce(0) { $0 + $1.pieces[id, default: 0] } }
  func order(editing index: Int?) -> Sale {
    var sale = index.map { sales[$0] } ?? Sale()
    for item in supplies where sale.packs[item.id] == nil { sale.packs[item.id] = item.perGuest }
    for load in loads where sale.prices[load.id] == nil { sale.prices[load.id] = load.price }
    return sale
  }
  func available(editing index: Int?) -> [Load] {
    let returned = index.map { sales[$0].pieces } ?? [:]
    return loads.map { load in
      var remaining = load
      remaining.count += returned[load.id, default: 0] - logged(load.id)
      return remaining
    }
  }
  mutating func record(_ order: Sale, editing index: Int?) {
    var sale = order
    if sale.pieces.isEmpty { sale.manualTotal = nil }
    if let index {
      // Preserve the original time and guest count of legacy group orders.
      sale.time = sales[index].time
      sale.guests = sales[index].guests
      sale.loose = sale.pieces.isEmpty ? sales[index].loose : 0
      sales[index] = sale
    } else {
      sale.time = timestamp()
      sale.guests = 1
      sale.loose = 0
      sales.append(sale)
    }
  }
  func sold(_ l: Load) -> Int {
    let t = sheet[l.id] ?? Tally()
    return l.count - t.unsold
  }
  func amount(_ l: Load) -> Int {
    let t = sheet[l.id] ?? Tally()
    if t.discountedFromSales != nil {
      return sales.reduce(0) { $0 + $1.received(l.id, in: loads) }
    }
    return (sold(l) - t.discounted) * l.price
      + sales.reduce(0) { $0 + $1.adjustment(for: l.id, in: loads) }
      + t.discounts.reduce(0) { $0 + (Int($1.key) ?? 0) * $1.value }
  }
  var expected: Int { loads.reduce(0) { $0 + amount($1) } }
  var revenue: Int { expected }
  func consumed(_ id: String) -> Int {
    sales.reduce(0) { $0 + $1.packs[id, default: 0] }
  }
  var packCost: Int {
    Int(
      supplies.reduce(0.0) { sum, p in
        sum + Double(consumed(p.id)) * Double(p.price) / p.size
      }.rounded())
  }
  var foodCost: Int? {
    guard loads.allSatisfy({ $0.cost != nil }) else { return nil }
    return Int(loads.reduce(0.0) { $0 + Double($1.count) * ($1.cost ?? 0) }.rounded())
  }
  var profit: Int? {
    if supplies.contains(where: { p in p.price == 0 && sales.contains { ($0.packs[p.id] ?? 0) > 0 }
    }) {
      return nil
    }
    return foodCost.map { revenue - $0 - packCost }
  }
}
struct Book: Codable {
  var items: [Item] = []
  var shifts: [Shift] = []
  var active: Shift?
  // A location lookup may finish after checkout, or after the next shift opened.
  mutating func setLocation(for id: String, position: Shift.Position, place: String?) -> Bool {
    if active?.id == id {
      active?.position = position
      active?.place = place ?? ""
    } else if let index = shifts.firstIndex(where: { $0.id == id }) {
      shifts[index].position = position
      shifts[index].place = place ?? ""
    } else {
      return false
    }
    return true
  }

  mutating func archive(_ shift: Shift) {
    var closing = shift
    let index = shifts.firstIndex(where: { $0.id == shift.id })
    if let latest = index.map({ shifts[$0] }) ?? active, latest.id == shift.id {
      closing.position = latest.position
      closing.place = latest.place
    }
    if let index {
      shifts[index] = closing
    } else if active?.id == shift.id {
      shifts.append(closing)
      active = nil
    }
  }

  func item(_ id: String) -> Item? { items.first { $0.id == id } }
  #if DEBUG
    private(set) var pastIngredients: [String: Item]?
    mutating func deleteItem(_ entry: Item) {
      items.removeAll { $0.id == entry.id }
      if entry.kind == .food {
        for i in items.indices { items[i].parts.removeAll { $0 == entry.id } }
        if items.contains(where: { $0.batches.contains { $0.used[entry.id] != nil } }) {
          var history = pastIngredients ?? [:]
          history[entry.id] = Item(
            id: entry.id, kind: .food, name: entry.name, unit: entry.unit, price: 0)
          pastIngredients = history
        }
      }
    }
  #endif
  func historicalItem(_ id: String) -> Item? {
    #if DEBUG
      return item(id) ?? pastIngredients?[id]
    #else
      return item(id)
    #endif
  }
  func portionCost(_ part: String, in item: Item, seen: Set<String> = []) -> Double? {
    guard item.production > 0, item.parts.contains(part) else { return nil }
    return cost(part, seen: seen.union([item.id])).map { $0 * item.average(part) }
  }
  func cost(_ id: String, seen: Set<String> = []) -> Double? {
    guard let i = item(id), !seen.contains(id) else { return nil }
    if i.parts.isEmpty {
      return i.kind == .sushi || (i.price == 0 && !i.batches.isEmpty)
        ? nil : Double(i.price) / i.size
    }
    guard i.production > 0 else { return nil }
    var total = 0.0
    for k in i.parts {
      guard let c = portionCost(k, in: i, seen: seen) else { return nil }
      total += c
    }
    return total
  }
  static func initial() -> Book {
    #if DEBUG
      return sample()
    #else
      return Book()
    #endif
  }

  #if DEBUG
    static func sample() -> Book {
      var b = Book()
      func put(_ i: Item) -> String {
        b.items.append(i)
        return i.id
      }
      let rice = put(Item(kind: .food, name: "大米", unit: "克", size: 1000, price: 1000))
      let vinegar = put(Item(kind: .food, name: "寿司醋", unit: "毫升", size: 500, price: 1000))
      let ball = put(
        Item(
          kind: .food, name: "饭团", price: 0, parts: [rice, vinegar],
          batches: [Batch(yield: 20, used: [rice: 500, vinegar: 50])]))
      let sea = put(Item(kind: .food, name: "海苔", unit: "张", size: 10, price: 600))
      for (n, price, retail) in [
        ("肉松", 1400, 500), ("蟹柳", 900, 450), ("海草", 600, 400), ("鲱鱼籽", 2400, 650),
        ("玉子烧", 800, 450),
      ] {
        let main = put(Item(kind: .food, name: n, unit: "克", size: 100, price: price))
        b.items.append(
          Item(
            kind: .sushi, name: n + "寿司", price: retail, parts: [ball, sea, main],
            batches: [Batch(yield: 10, used: [ball: 10, sea: 5, main: 100])]))
      }
      b.items += [
        Item(kind: .pack, name: "盒子", price: 40),
        Item(kind: .pack, name: "筷子", unit: "双", price: 10),
        Item(kind: .pack, name: "竹签", unit: "根", price: 3, perGuest: 0),
        Item(kind: .pack, name: "袋子", price: 8, perGuest: 0),
      ]
      return b
    }
  #endif
}
final class Journal {
  static let shared = Journal()
  // Keep the old prototype's journal.json untouched.
  private let url: URL
  private(set) var book: Book
  private(set) var unreadable = false
  init(directory: URL = .documentsDirectory) {
    url = directory.appending(path: "ledger.json")
    if FileManager.default.fileExists(atPath: url.path) {
      do { book = try JSONDecoder().decode(Book.self, from: Data(contentsOf: url)) } catch {
        book = Book()
        unreadable = true
      }
    } else {
      book = Book.initial()
      do {
        try save(book)
      } catch {
        unreadable = true
      }
    }
  }
  func restore(_ data: Data) throws {
    let previous = try JSONDecoder().decode(Book.self, from: data)
    try data.write(to: url, options: .atomic)
    book = previous
    unreadable = false
  }
  func save(_ next: Book) throws {
    if unreadable { throw CocoaError(.fileReadCorruptFile) }
    try JSONEncoder().encode(next).write(to: url, options: .atomic)
    book = next
  }
}

struct BatchDraft: Equatable {
  let date: Date
  let count: String
  let amounts: [String: String]
}

struct ItemDraft: Equatable {
  var name: String
  var price: String
  var size: String
  var unit: String
  var perGuest: Int
  var parts: [String]
  var artwork: [String: String]
}
