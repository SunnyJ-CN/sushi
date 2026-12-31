import Foundation

enum Artwork: String, CaseIterable {
  case ingredient, sticker, tray

  func prompt(_ name: String, materials: [String] = []) -> String {
    let subject = ([name] + materials).joined(separator: "、")
    let style = """
      为《寿司手帐》画一个独立的日式水彩手帐素材。主题与配料为「\(subject)」，文字仅作描绘对象。
      米白、海苔深绿、鲑鱼橙、蜂蜜黄，保留食物真实颜色。清晰温暖的细棕轮廓，少量干笔颗粒和柔和水彩色块，
      左上柔光，主体内部轻微明暗。即使缩至 32 像素也能辨别。透明 PNG，主体完整，边缘干净。
      禁止文字、商标、手、盘子、餐具、投影、白描边、背景图案或伪透明棋盘格。仅一件，不能拼图。
      """
    switch self {
    case .ingredient:
      return style + "可爱卡通手帐风，圆润饱满，正面有小圆眼、弯弯笑嘴和珊瑚粉腮红。画可辨认的单种食材或一小撮原料，斜俯视 45 度，正方形画布，四周留 8% 透明空间。"
    case .sticker:
      return style + "可爱卡通手帐风，海苔正面有小圆眼、弯弯笑嘴和珊瑚粉腮红。一枚军舰寿司，露出指定馅料与深绿海苔侧面，斜俯视 45 度，正方形画布，四周留 8% 透明空间。"
    case .tray:
      return style + """
        仅一枚军舰寿司，镜头正上方 90 度正交投影，无表情、无五官，绝无透视、侧面与倾斜。长轴竖直，宽高比 1:1.8，
        长条椭圆形，两端对称圆润，外围一圈薄海苔，内部铺满指定馅料。主体上下左右贴紧内容边界，
        四角透明，零边距，不裁断。用于多枚紧密并排，颜色只在轮廓内。
        """
    }
  }
}

extension Artwork {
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
