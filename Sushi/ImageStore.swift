import Security
import UIKit
import Vision

enum Token {
  private static var query: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "SushiJournal.Bailian", kSecAttrAccount as String: "beijing",
    ]
  }
  static func read() -> String {
    var q = query
    q[kSecReturnData as String] = true
    var data: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &data) == errSecSuccess, let d = data as? Data
    else { return "" }
    return String(decoding: d, as: UTF8.self)
  }
  static func save(_ text: String) -> Bool {
    if text.isEmpty {
      let s = SecItemDelete(query as CFDictionary)
      return s == errSecSuccess || s == errSecItemNotFound
    }
    let fields =
      [
        kSecValueData as String: Data(text.utf8),
        kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
      ] as [String: Any]
    let s = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
    if s == errSecItemNotFound {
      return SecItemAdd(query.merging(fields) { _, v in v } as CFDictionary, nil) == errSecSuccess
    }
    return s == errSecSuccess
  }
}
extension Artwork {
  func file(_ id: String) -> URL { URL.documentsDirectory.appending(path: "\(id)-\(rawValue).png") }
  func image(_ id: String, name: String) -> UIImage? {
    if let custom = UIImage(contentsOfFile: file(id).path) { return custom }
    guard let key = bundledName(for: name) else { return nil }
    return UIImage(named: key)
  }
  func generate(_ item: Item, names: [String], key: String) async throws {
    let prompt = prompt(item.name, materials: names).replacingOccurrences(
      of: "透明 PNG", with: "纯白单色背景，便于抠图"
    ).replacingOccurrences(of: "透明空间", with: "空白").replacingOccurrences(
      of: "四角透明，零边距", with: "四角纯白，主体居中，背景只留少量空白")
    let data = try await Bailian.fetch(prompt, key: key)
    try cutout(data).write(to: file(item.id), options: .atomic)
  }
  func cutout(_ data: Data) throws -> Data {
    let failure = Bailian.Failure(reason: "未能分离主体，请换一张图。生成可能已计费。")
    let handler = VNImageRequestHandler(data: data)
    let request = VNGenerateForegroundInstanceMaskRequest()
    try handler.perform([request])
    guard let result = request.results?.first else { throw failure }
    let pixels = try result.generateMaskedImage(
      ofInstances: result.allInstances, from: handler, croppedToInstancesExtent: true)
    let image = CIImage(cvPixelBuffer: pixels)
    guard let cg = CIContext().createCGImage(image, from: image.extent) else { throw failure }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = false
    let size = self == .tray ? CGSize(width: 200, height: 360) : CGSize(width: 320, height: 320)
    let rect = CGRect(origin: .zero, size: size)
    return UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
      if self == .tray {
        UIBezierPath(roundedRect: rect, cornerRadius: 100).addClip()
        UIImage(cgImage: cg).draw(in: rect)
      } else {
        let scale = 296 / max(image.extent.width, image.extent.height)
        let w = image.extent.width * scale
        let h = image.extent.height * scale
        UIImage(cgImage: cg).draw(
          in: CGRect(x: (320 - w) / 2, y: (320 - h) / 2, width: w, height: h))
      }
    }
  }
}
