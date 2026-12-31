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
    for l in loads where sheet[l.id] == nil {
      sheet[l.id] = Tally(discounts: recordedDiscounts(l))
    }
  }
  var problem: String? {
    if let end, end < start || sales.contains(where: { $0.time > end || $0.time < start }) {
      return "营业时间必须覆盖所有订单"
    }
    var missing = 0
    for l in loads {
      guard let t = sheet[l.id] else { return "请核对" + l.name }
      let sold = sold(l)
      let known = recordedDiscounts(l)
      if sold < logged(l.id) { return l.name + " · 售出少于详单，请检查报废和自留数" }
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
      missing += sold - logged(l.id)
    }
    if missing < sales.reduce(0, { $0 + $1.loose }) { return "售出量少于已记个数，请检查未分口味的订单" }
    return nil
  }
}
