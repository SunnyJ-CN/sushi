import PhotosUI
import UIKit

func thumbnail(_ item: Item) -> UIView {
  let icon: UIImage?
  if item.kind == .pack {
    icon = Artwork.supplyName(item.name).flatMap { UIImage(named: $0) }
  } else {
    icon = (item.kind == .sushi ? Artwork.sticker : Artwork.ingredient).image(item.id, name: item.name)
  }
  if let image = icon {
    let v = UIImageView(image: image)
    v.contentMode = .scaleAspectFit
    NSLayoutConstraint.activate([
      v.widthAnchor.constraint(equalToConstant: 56), v.heightAnchor.constraint(equalToConstant: 56),
    ])
    return v
  }
  if item.kind == .sushi {
    let preview = UIGraphicsImageRenderer(size: CGSize(width: 56, height: 56)).image { ctx in
      ctx.cgContext.translateBy(x: 28, y: 28)
      ctx.cgContext.rotate(by: 0.45)
      let rect = CGRect(x: -14, y: -25, width: 28, height: 50)
      if let image = Artwork.tray.image(item.id, name: item.name) {
        image.draw(in: rect)
      } else {
        Tray.paint(item.name, rect)
      }
    }
    let v = UIImageView(image: preview)
    v.contentMode = .center
    v.widthAnchor.constraint(equalToConstant: 56).isActive = true
    return v
  }
  return label(item.kind == .food ? "🌿" : "🥢", 28)
}
extension Tray {
  func loadImages() {
    images.removeAll()
    for l in loads { images[l.id] = Artwork.tray.image(l.id, name: l.name) }
  }
}
extension Detail: PHPickerViewControllerDelegate {
  func illustrations(_ item: Item) {
    add(
      button(Token.read().isEmpty ? "设置百炼 API Key" : "管理百炼密钥") { [unowned self] in
        let a = UIAlertController(
          title: "阿里云百炼 · 华北 2（北京）", message: "密钥仅存本机钥匙串。留空保存将移除密钥。", preferredStyle: .alert)
        a.addTextField {
          $0.isSecureTextEntry = true
          $0.placeholder = "粘贴 API Key"
          $0.autocorrectionType = .no
          $0.autocapitalizationType = .none
        }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(
          UIAlertAction(title: "保存", style: .default) { [weak self, weak a] _ in
            guard let text = a?.textFields?.first?.entry else { return }
            if Token.save(text) { self?.refresh() } else { self?.alert("钥匙串保存失败") }
          })
        present(a, animated: true)
      })
    for art in (item.kind == .food ? [Artwork.ingredient] : [.sticker, .tray]) {
      let image = UIImageView(image: art.image(key, name: item.name))
      image.contentMode = .scaleAspectFit
      image.heightAnchor.constraint(equalToConstant: image.image == nil ? 0 : 116).isActive = true
      let title = art == .tray ? "军舰俯视图" : "手帐图标"
      let busy = Self.pending.contains(art.file(key))
      let generate = button(busy ? "生成中…" : "生成 ¥0.1") { [unowned self] in
        let token = Token.read()
        guard !token.isEmpty else { return alert("请先设置百炼北京地域密钥") }
        alert("向百炼发送名称和配料生成" + title + "，约 0.1 元。成功后替换原图。") { [weak self] in
          guard let self, Self.pending.insert(art.file(item.id)).inserted else { return }
          let names = item.parts.compactMap { self.book.item($0)?.name }
          self.refresh()
          Task { [weak self] in
            defer {
              Detail.pending.remove(art.file(item.id))
              self?.refresh()
            }
            do { try await art.generate(item, names: names, key: token) } catch {
              self?.alert(error.localizedDescription)
            }
          }
        }
      }
      generate.isEnabled = !busy
      let pick = button("相册导入") { [unowned self] in
        var config = PHPickerConfiguration()
        config.filter = .images
        let p = PHPickerViewController(configuration: config)
        p.delegate = self
        p.title = art.rawValue
        present(p, animated: true)
      }
      pick.isEnabled = !busy
      add(card(label(title, 17), image, row(generate, pick)))
    }
  }
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let art = Artwork(rawValue: picker.title ?? ""), let source = results.first?.itemProvider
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
