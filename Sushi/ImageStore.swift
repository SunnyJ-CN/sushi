import UIKit

extension Artwork {
  func image(_ id: String, name: String) -> UIImage? {
    image(id, name: name, selection: Journal.shared.book.item(id)?.artwork?[rawValue])
  }

  func image(_ id: String, name: String, selection: String?) -> UIImage? {
    if let selection, let chosen = UIImage(named: selection) { return chosen }
    // Keep reading pictures imported with earlier releases until the user selects a replacement.
    let file = URL.documentsDirectory.appending(path: "\(id)-\(rawValue).png")
    if let legacy = UIImage(contentsOfFile: file.path) { return legacy }
    return UIImage(named: asset(for: name)) ?? UIImage(named: Self.placeholder)
  }
}
