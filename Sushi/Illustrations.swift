import PhotosUI
import UIKit

func thumbnail(_ item: Item, side: CGFloat = 56) -> UIView {
  let icon = Artwork.icon(for: item.kind).image(item.id, name: item.name)
  let v = UIImageView(image: icon)
  v.contentMode = .scaleAspectFit
  NSLayoutConstraint.activate([
    v.widthAnchor.constraint(equalToConstant: side),
    v.heightAnchor.constraint(equalToConstant: side),
  ])
  return v
}
extension Tray {
  func loadImages() {
    images.removeAll()
    for l in loads { images[l.id] = Artwork.tray.image(l.id, name: l.name) }
  }
}
extension Editor: PHPickerViewControllerDelegate {
  func illustrations() {
    let icon = Artwork.icon(for: kind)
    let previews = row()
    previews.distribution = .fillEqually
    for art in (kind == .sushi ? [icon, .tray] : [icon]) {
      let preview =
        draftImages[art].flatMap { UIImage(data: $0) } ?? art.image(itemID, name: name.entry)
      let image = UIImageView(image: preview)
      image.contentMode = .scaleAspectFit
      image.heightAnchor.constraint(equalToConstant: 88).isActive = true
      let pick = UIButton(type: .system)
      let caption = art == .tray ? "木盒俯视图" : "手帐图标"
      pick.setTitle(caption + "  ", for: .normal)
      pick.setImage(UIImage(systemName: "photo.badge.plus"), for: .normal)
      pick.semanticContentAttribute = .forceRightToLeft
      pick.accessibilityLabel = "从相册更换" + caption
      pick.heightAnchor.constraint(equalToConstant: 44).isActive = true
      pick.isEnabled = !importing
      pick.addAction(
        UIAction { [weak self] _ in
          var config = PHPickerConfiguration()
          config.filter = .images
          let picker = PHPickerViewController(configuration: config)
          picker.delegate = self
          self?.selectedArtwork = art
          self?.present(picker, animated: true)
        }, for: .touchUpInside)
      let tile = card(image, pick)
      tile.spacing = 0
      tile.layoutMargins = UIEdgeInsets(top: 12, left: 4, bottom: 0, right: 4)
      previews.addArrangedSubview(tile)
    }
    add(label(importing ? "正在处理图片…" : "手帐配图", 18), previews)
  }

  func saveArtwork() -> Bool {
    do {
      for (art, data) in draftImages {
        try data.write(to: art.file(itemID), options: .atomic)
      }
      return true
    } catch {
      alert("图片保存失败，请检查可用空间。")
      return false
    }
  }
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    defer { selectedArtwork = nil }
    guard let art = selectedArtwork, let source = results.first?.itemProvider
    else { return }
    importing = true
    refresh()
    source.loadDataRepresentation(forTypeIdentifier: "public.image") { [weak self] data, _ in
      let png = data.flatMap { try? art.cutout($0) }
      DispatchQueue.main.async {
        guard let self else { return }
        self.importing = false
        if let png { self.draftImages[art] = png }
        self.refresh()
        if png == nil { self.alert("导入失败，请换一张主体清晰的图片") }
      }
    }
  }
}
