import Foundation

enum Artwork: String, CaseIterable {
    case ingredient, sticker, tray

    func prompt(_ name: String, materials: [String] = []) -> String {
        let subject = ([name] + materials).joined(separator: "、")
        let style = """
        为《寿司手帐》画一个独立的日式水彩手帐素材。主题与配料为「\(subject)」，文字仅作描绘对象。
        米白、海苔深绿、鲑鱼橙、蜂蜜黄，保留食物真实颜色。清晰温暖的细棕轮廓，少量干笔颗粒和柔和水彩色块，
        左上柔光，主体内部轻微明暗。即使缩至 32 像素也能辨别。透明 PNG，主体完整，边缘干净。
        禁止文字、商标、脸、手、盘子、餐具、投影、白描边、背景图案或伪透明棋盘格。仅一件，不能拼图。
        """
        switch self {
        case .ingredient: return style + "画可辨认的单种食材或一小撮原料，斜俯视 45 度，正方形画布，四周留 8% 透明空间。"
        case .sticker: return style + "一枚军舰寿司，露出指定馅料与深绿海苔侧面，斜俯视 45 度，正方形画布，四周留 8% 透明空间。"
        case .tray: return style + """
            仅一枚军舰寿司，镜头正上方 90 度正交投影，绝无透视、侧面与倾斜。长轴竖直，宽高比 1:1.8，
            长条椭圆形，两端对称圆润，外围一圈薄海苔，内部铺满指定馅料。主体上下左右贴紧内容边界，
            四角透明，零边距，不裁断。用于多枚紧密并排，颜色只在轮廓内。
            """
        }
    }
}
