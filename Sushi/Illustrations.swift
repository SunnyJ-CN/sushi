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
extension Editor {
  func illustrations() {
    let icon = Artwork.icon(for: kind)
    let previews = row()
    previews.distribution = .fillEqually
    for art in (kind == .sushi ? [icon, .tray] : [icon]) {
      let caption = art == .tray ? "木盒俯视图" : "手帐图标"
      let tile = galleryTile(
        caption, image: art.image(itemID, name: name.entry, selection: draftArtwork[art.rawValue]),
        selected: false, side: 76
      ) { [weak self] in
        guard let self else { return }
        view.endEditing(true)
        let picker = ArtworkGallery()
        picker.art = art
        picker.selection = draftArtwork[art.rawValue]
        picker.automatic = art.image(itemID, name: name.entry, selection: nil)
        picker.choose = { [weak self] key in
          self?.draftArtwork[art.rawValue] = key
          self?.refresh()
        }
        picker.title = "选择" + caption
        let nav = UINavigationController(rootViewController: picker)
        nav.sheetPresentationController?.prefersGrabberVisible = true
        nav.sheetPresentationController?.detents = [.medium(), .large()]
        self.present(nav, animated: true)
      }
      tile.accessibilityLabel = "从内置图库选择" + caption
      previews.addArrangedSubview(tile)
    }
    add(label("手帐配图", 18), previews)
  }
}

private func galleryTile(
  _ title: String, image: UIImage?, selected: Bool, side: CGFloat = 56, action: @escaping () -> Void
) -> UIButton {
  var config = UIButton.Configuration.filled()
  config.baseBackgroundColor = selected ? green.withAlphaComponent(0.1) : .white
  config.baseForegroundColor = green
  config.title = title
  config.image = image?.preparingThumbnail(of: CGSize(width: side, height: side))?
    .withRenderingMode(.alwaysOriginal)
  config.imagePlacement = .top
  config.imagePadding = 6
  config.cornerStyle = .large
  config.contentInsets = .init(top: 10, leading: 2, bottom: 10, trailing: 2)
  config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { input in
    var output = input
    output.font = .systemFont(ofSize: 14, weight: .medium)
    return output
  }
  if selected {
    config.background.strokeColor = green
    config.background.strokeWidth = 1.5
  }
  let b = UIButton(configuration: config)
  b.addAction(UIAction { _ in action() }, for: .touchUpInside)
  b.heightAnchor.constraint(equalToConstant: side + 50).isActive = true
  if selected { b.accessibilityTraits.insert(.selected) }
  return b
}

private final class ArtworkGallery: Page {
  var art: Artwork = .sticker
  var selection: String?
  var automatic: UIImage?
  var choose: ((String?) -> Void)?
  override func drawPage() {
    navigationItem.leftBarButtonItem = UIBarButtonItem(
      systemItem: .cancel,
      primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
    for (title, entries) in art.sections {
      add(label(title, 18))
      for start in stride(from: 0, to: entries.count, by: 3) {
        let line = row()
        line.distribution = .fillEqually
        for choice in entries[start..<min(entries.count, start + 3)] {
          line.addArrangedSubview(tile(choice.title, UIImage(named: choice.key), choice.key))
        }
        while line.arrangedSubviews.count < 3 { line.addArrangedSubview(UIView()) }
        add(line)
      }
    }
    let defaults = row(
      tile("原图", automatic, nil),
      tile("默认图", UIImage(named: Artwork.placeholder), Artwork.placeholder))
    defaults.distribution = .fillEqually
    add(label("其他", 18), defaults)
  }
  private func tile(_ title: String, _ image: UIImage?, _ key: String?) -> UIButton {
    galleryTile(title, image: image, selected: selection == key) { [weak self] in
      self?.choose?(key)
      self?.dismiss(animated: true)
    }
  }
}
