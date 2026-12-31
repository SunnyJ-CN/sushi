import UIKit
import Vision

extension Artwork {
  func file(_ id: String) -> URL { URL.documentsDirectory.appending(path: "\(id)-\(rawValue).png") }
  func image(_ id: String, name: String) -> UIImage? {
    if let custom = UIImage(contentsOfFile: file(id).path) { return custom }
    guard let key = bundledName(for: name) else { return nil }
    return UIImage(named: key)
  }
  func cutout(_ data: Data) throws -> Data {
    let failure = CocoaError(.fileReadCorruptFile)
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
