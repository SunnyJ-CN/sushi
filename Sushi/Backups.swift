import UIKit

class Backups: Page {
  let folder = URL.documentsDirectory.appending(path: "LedgerSnapshots", directoryHint: .isDirectory)
  func snapshot() throws {
    guard !Journal.shared.unreadable else { throw CocoaError(.fileReadCorruptFile) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appending(path: "\(Date().timeIntervalSince1970).json")
    try JSONEncoder().encode(book).write(to: file, options: .atomic)
  }
  override func drawPage() {
    add(label("保存档案、制作记录、营业数据与当前场次。图片保留原状。备份仅保存在此设备内，删除 App 会一同删除。"))
    if !Journal.shared.unreadable {
      add(
        button("保存当前账本", true) { [unowned self] in
          do {
            try snapshot()
            refresh()
          } catch { alert("保存失败，请检查可用空间") }
        })
    }
    let files =
      (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil))
      ?? []
    for url in files.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }) {
      guard let timestamp = Double(url.deletingPathExtension().lastPathComponent) else { continue }
      let date = Date(timeIntervalSince1970: timestamp)
      add(
        card(
          label(date.formatted(date: .numeric, time: .standard), 17),
          button("恢复此版本") { [unowned self] in
            alert("恢复将替换当前账本及营业场次。可读取的当前账本会先自动备份。") { [weak self] in
              guard let self else { return }
              do {
                if !Journal.shared.unreadable { try self.snapshot() }
                try Journal.shared.restore(Data(contentsOf: url))
                self.view.window?.rootViewController = Tabs()
              } catch { self.alert("恢复失败，账本未替换") }
            }
          }))
    }
  }
}
