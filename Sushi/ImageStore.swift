import UIKit
import Vision

extension Artwork {
  func file(_ id: String) -> URL { URL.documentsDirectory.appending(path: "\(id)-\(rawValue).png") }
  func image(_ id: String, name: String) -> UIImage? {
    if let custom = UIImage(contentsOfFile: file(id).path) { return custom }
    return UIImage(named: asset(for: name)) ?? UIImage(named: Self.placeholder)
  }
  func cutout(_ data: Data) throws -> Data {
    // Keep the original transparent edges of imported illustrations.
    if let source = UIImage(data: data), let cg = source.cgImage,
      [.first, .last, .premultipliedFirst, .premultipliedLast].contains(cg.alphaInfo),
      let alpha = CGContext(
        data: nil, width: 32, height: 32, bitsPerComponent: 8,
        bytesPerRow: 128, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue
          | CGImageAlphaInfo.premultipliedLast.rawValue)
    {
      alpha.draw(cg, in: CGRect(x: 0, y: 0, width: 32, height: 32))
      if let bytes = alpha.data?.assumingMemoryBound(to: UInt8.self) {
        let mask = stride(from: 3, to: 4096, by: 4).map { bytes[$0] }
        if mask.contains(where: { $0 < 16 }) && mask.contains(where: { $0 > 128 }),
          let png = source.pngData()
        {
          return png
        }
      }
    }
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
