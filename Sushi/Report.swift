import Foundation

struct Product {
  var name: String
  var count = 0, sold = 0, waste = 0, discounted = 0, amount = 0
  var cost: Double? = 0
  var margin: Int? { cost.map { amount - Int($0.rounded()) } }
}
struct Report {
  var shifts: [Shift]
  var revenue = 0, guests = 0, sold = 0, total = 0, waste = 0, discounted = 0
  var profit: Int? = 0
  var products = [String: Product]()
  var traffic = [Int: Int]()
  var timed = [Int: Int]()
  var known: Int { timed.values.reduce(0, +) }
  init(_ shifts: [Shift]) {
    self.shifts = shifts
    for s in shifts {
      guests += s.guests
      revenue += s.revenue
      if let p = s.profit { profit? += p } else { profit = nil }
      for l in s.loads {
        let t = s.sheet[l.id] ?? Tally()
        let n = s.sold(l)
        sold += n
        total += l.count
        waste += t.unsold
        discounted += t.discounted
        var item = products[l.id] ?? Product(name: l.name)
        item.sold += n
        item.count += l.count
        item.waste += t.unsold
        item.discounted += t.discounted
        item.amount += s.amount(l)
        if let c = l.cost { item.cost? += c * Double(l.count) } else { item.cost = nil }
        products[l.id] = item
      }
      for order in s.sales {
        let c = Calendar.current.dateComponents([.hour, .minute], from: order.time)
        let bucket = (c.hour ?? 0) * 2 + (c.minute ?? 0) / 30
        traffic[bucket, default: 0] += order.guests
        timed[bucket, default: 0] += order.pieces.values.reduce(0, +) + order.loose
      }
    }
  }
}
func ratio(_ n: Int, _ d: Int) -> String {
  d == 0 ? "—" : String(format: "%.1f%%", 100 * Double(n) / Double(d))
}
