import PhotosUI
import UIKit

func thumbnail(_ item: Item) -> UIView {
  let icon = Artwork.icon(for: item.kind).image(item.id, name: item.name)
  let v = UIImageView(image: icon)
  v.contentMode = .scaleAspectFit
  NSLayoutConstraint.activate([
    v.widthAnchor.constraint(equalToConstant: 56), v.heightAnchor.constraint(equalToConstant: 56),
  ])
  return v
}
extension Tray {
  func loadImages() {
    images.removeAll()
    for l in loads { images[l.id] = Artwork.tray.image(l.id, name: l.name) }
  }
}
extension Detail: PHPickerViewControllerDelegate {
  func illustrations(_ item: Item) {
    let icon = Artwork.icon(for: item.kind)
    for art in (item.kind == .sushi ? [icon, .tray] : [icon]) {
      let image = UIImageView(image: art.image(key, name: item.name))
      image.contentMode = .scaleAspectFit
      image.heightAnchor.constraint(equalToConstant: image.image == nil ? 0 : 116).isActive = true
      let title = art == .tray ? "军舰俯视图" : "手帐图标"
      let pick = button("相册导入") { [unowned self] in
        var config = PHPickerConfiguration()
        config.filter = .images
        let p = PHPickerViewController(configuration: config)
        p.delegate = self
        selectedArtwork = art
        present(p, animated: true)
      }
      add(card(label(title, 17), image, pick))
    }
  }
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    defer { selectedArtwork = nil }
    guard let art = selectedArtwork, let source = results.first?.itemProvider
    else { return }
    source.loadDataRepresentation(forTypeIdentifier: "public.image") { [weak self] data, _ in
      guard let data, let png = try? art.cutout(data) else {
        DispatchQueue.main.async { self?.alert("导入失败，请换一张主体清晰的图片") }
        return
      }
      DispatchQueue.main.async {
        guard let self else { return }
        do {
          try png.write(to: art.file(self.key), options: .atomic)
          self.refresh()
        } catch { self.alert(error.localizedDescription) }
      }
    }
  }
}
