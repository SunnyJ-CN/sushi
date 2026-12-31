import Foundation

enum Artwork: String, CaseIterable {
  case ingredient, sticker, tray

  static func supplyName(_ name: String) -> String? {
    switch name.trimmingCharacters(in: .whitespacesAndNewlines) {
    case "筷子", "一次性筷子": return "pack-chopsticks"
    case "盒子", "餐盒", "寿司盒", "打包盒": return "pack-box"
    case "竹签": return "pack-skewers"
    case "袋子", "打包袋", "手提袋": return "pack-bag"
    default: return nil
    }
  }
  static let fillings = ["肉松": "floss", "蟹柳": "crab", "海草": "wakame", "鲱鱼籽": "roe", "玉子烧": "egg"]
  func bundledName(for name: String) -> String? {
    var base = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if self != .ingredient {
      for suffix in ["寿司", "军舰"] where base.hasSuffix(suffix) { base.removeLast(suffix.count) }
    }
    if let key = Self.fillings[base] { return rawValue + "-" + key }
    guard self == .ingredient else { return nil }
    return ["大米": "rice", "寿司醋": "vinegar", "海苔": "nori", "饭团": "ball", "米饭": "ball"][base].map {
      "ingredient-" + $0
    }
  }
}
