import UIKit

class Refill: Page {
  var shift = Shift()
  override func drawPage() {
    var extra = Counts()
    add(label("沿用本场各款的售价和成本，确认后计入带出总量。"))
    for l in shift.loads {
      add(card(row(label(l.name, 17), step(0) { extra[l.id] = $0 })))
    }
    add(
      button("确认补货", true) { [unowned self] in
        let counts = extra.filter { $0.value > 0 }
        guard !counts.isEmpty else { return alert("请先增加数量") }
        guard var next = book.active, next.id == shift.id else { return }
        for index in next.loads.indices {
          let id = next.loads[index].id
          next.loads[index].count += counts[id] ?? 0
        }
        next.restocks.append(Restock(time: shift.timestamp(), counts: counts))
        if write({ $0.active = next }) { back() }
      })
  }
}
