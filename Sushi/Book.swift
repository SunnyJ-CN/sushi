import Foundation

typealias Counts = [String: Int]
func yuan(_ cents: Double, precision: Int = 2) -> String {
  (cents / 100).formatted(
    .number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(
      .fractionLength(0...precision)))
}
func money(_ x: Int) -> String { "¥" + yuan(Double(x)) }
func decimal(_ x: Double) -> String { String(format: "%.4g", x) }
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
struct Sale: Codable {
  var time = Date()
  var guests = 1
  var pieces: Counts = [:]
  var prices: Counts = [:]
  var packs: Counts = [:]
  var loose = 0
  var total: Int { pieces.reduce(0) { $0 + $1.value * prices[$1.key, default: 0] } }
}
struct Tally: Codable {
  var waste = 0, other = 0
  var discounts: Counts = [:]
  var discounted: Int { discounts.values.reduce(0, +) }
}
struct Restock: Codable {
  var time = Date()
  var counts: Counts
}
struct Shift: Codable {
  var restocks: [Restock] = []
  var id = UUID().uuidString
  var start = Date()
  var end: Date?
  var place = ""
  var weather = ""
  var loads: [Load] = []
  var supplies: [Item] = []
  var sales: [Sale] = []
  var sheet: [String: Tally] = [:]
  var note = ""
  var guests: Int { sales.reduce(0) { $0 + $1.guests } }
  func logged(_ id: String) -> Int { sales.reduce(0) { $0 + $1.pieces[id, default: 0] } }
  func sold(_ l: Load) -> Int {
    let t = sheet[l.id] ?? Tally()
    return l.count - t.waste - t.other
  }
  func amount(_ l: Load) -> Int {
    let t = sheet[l.id] ?? Tally()
    return (sold(l) - t.discounted) * l.price
      + t.discounts.reduce(0) { $0 + (Int($1.key) ?? 0) * $1.value }
  }
  var expected: Int { loads.reduce(0) { $0 + amount($1) } }
  var revenue: Int { expected }
  var packCost: Int {
    Int(
      supplies.reduce(0.0) { sum, p in
        sum + Double(sales.reduce(0) { $0 + $1.packs[p.id, default: 0] }) * Double(p.price) / p.size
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
  func item(_ id: String) -> Item? { items.first { $0.id == id } }
  func portionCost(_ part: String, in item: Item, seen: Set<String> = []) -> Double? {
    guard item.production > 0, item.parts.contains(part) else { return nil }
    return cost(part, seen: seen.union([item.id])).map { $0 * item.average(part) }
  }
  func cost(_ id: String, seen: Set<String> = []) -> Double? {
    guard let i = item(id), !seen.contains(id) else { return nil }
    if i.parts.isEmpty { return i.kind == .sushi ? nil : Double(i.price) / i.size }
    guard i.production > 0 else { return nil }
    var total = 0.0
    for k in i.parts {
      guard let c = portionCost(k, in: i, seen: seen) else { return nil }
      total += c
    }
    return total
  }
  static func starter() -> Book {
    Book(items: [
      Item(kind: .pack, name: "盒子", price: 0),
      Item(kind: .pack, name: "竹签", unit: "根", price: 0, perGuest: 0),
      Item(kind: .pack, name: "筷子", unit: "双", price: 0),
      Item(kind: .pack, name: "袋子", price: 0, perGuest: 0),
    ])
  }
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
      ("肉松", 1400, 500), ("蟹柳", 900, 450), ("海草", 600, 400), ("鲱鱼籽", 2400, 650), ("玉子烧", 800, 450),
    ] {
      let main = put(Item(kind: .food, name: n, unit: "克", size: 100, price: price))
      b.items.append(
        Item(
          kind: .sushi, name: n + "寿司", price: retail, parts: [ball, sea, main],
          batches: [Batch(yield: 10, used: [ball: 10, sea: 5, main: 100])]))
    }
    b.items += [
      Item(kind: .pack, name: "盒子", price: 40), Item(kind: .pack, name: "筷子", unit: "双", price: 10),
      Item(kind: .pack, name: "竹签", unit: "根", price: 3, perGuest: 0),
      Item(kind: .pack, name: "袋子", price: 8, perGuest: 0),
    ]
    return b
  }
  var missingExamples: Bool {
    let current = Set(
      items.filter { $0.kind == .sushi }.compactMap { Artwork.sticker.bundledName(for: $0.name) })
    return current.count < Artwork.fillings.count
  }
  // Existing prices and recipes win. Remap the sample references to the actual local IDs.
  mutating func addExamples() throws {
    var ids = [String: String]()
    var merged = items
    for var entry in Book.sample().items where entry.kind != .pack {
      if let existing = merged.first(where: { i in
        guard i.kind == entry.kind else { return false }
        if i.kind == .sushi {
          return Artwork.sticker.bundledName(for: i.name)
            == Artwork.sticker.bundledName(for: entry.name)
        }
        return i.name == entry.name
      }) {
        guard existing.unit == entry.unit || (entry.name == "饭团" && existing.unit == "份") else {
          throw ExampleConflict(name: entry.name, unit: entry.unit)
        }
        ids[entry.id] = existing.id
        continue
      }
      entry.parts = entry.parts.map { ids[$0] ?? $0 }
      for k in entry.batches.indices {
        let usage = entry.batches[k].used
        entry.batches[k].used = Dictionary(
          uniqueKeysWithValues: usage.map { (ids[$0.key] ?? $0.key, $0.value) })
      }
      merged.append(entry)
    }
    items = merged
  }
  struct ExampleConflict: LocalizedError {
    let name: String, unit: String
    var errorDescription: String? { "已有" + name + "的单位与示例（" + unit + "）不一致，未改动账本。" }
  }

}
final class Journal {
  static let shared = Journal()
  private let url = URL.documentsDirectory.appending(path: "journal.json")
  private(set) var book: Book
  private(set) var unreadable = false
  init() {
    if FileManager.default.fileExists(atPath: url.path) {
      do { book = try JSONDecoder().decode(Book.self, from: Data(contentsOf: url)) } catch {
        book = Book()
        unreadable = true
      }
    } else {
      book = Book.sample()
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
