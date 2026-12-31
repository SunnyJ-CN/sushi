import Foundation

extension Shift {
  func recordedDiscounts(_ l: Load) -> Counts {
    var result = Counts()
    for s in sales {
      if let price = s.prices[l.id], price < l.price, let n = s.pieces[l.id] {
        result[String(price), default: 0] += n
      }
    }
    return result
  }
  mutating func prepare() {
    // Closed ledgers may contain historic sales counted by hand. Preserve them.
    guard end == nil else { return }
    for l in loads {
      let discounted = sales.reduce(0) { count, sale in
        guard let n = sale.pieces[l.id], n > 0 else { return count }
        return count + (sale.received(l.id, in: loads) < n * l.price ? n : 0)
      }
      sheet[l.id] = Tally(waste: max(0, l.count - logged(l.id)), discountedFromSales: discounted)
    }
  }
  var problem: String? {
    if let end, end < start || sales.contains(where: { $0.time > end || $0.time < start }) {
      return "营业时间必须覆盖所有订单"
    }
    for l in loads {
      guard let t = sheet[l.id] else { return "请核对" + l.name }
      let sold = sold(l)
      if sold < logged(l.id) { return l.name + " · 流水数量超过库存，请检查订单" }
      if t.discountedFromSales != nil { continue }
      let known = recordedDiscounts(l)
      if t.discounts.contains(where: {
        (Int($0.key) ?? -1) < 0 || (Int($0.key) ?? 0) >= l.price || $0.value < 0
      }) {
        return l.name + " · 折后价必须低于原价"
      }
      if known.contains(where: { t.discounts[$0.key, default: 0] < $0.value }) {
        return l.name + " · 折价少于已记数量"
      }
      let original = logged(l.id) - known.values.reduce(0, +)
      if sold - t.discounted < original { return l.name + " · 折价量过多，检查原价详单" }
    }
    return nil
  }
}
