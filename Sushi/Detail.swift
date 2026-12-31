import UIKit

final class Detail: Page {
  var key = ""
  private let ink = UIColor(red: 0.32, green: 0.23, blue: 0.16, alpha: 1)
  private let muted = UIColor(red: 0.39, green: 0.42, blue: 0.34, alpha: 1)

  // Keep the action outside the scroll view so the recipe can move underneath it.
  private lazy var recordButton: UIButton = {
    var config = UIButton.Configuration.filled()
    config.cornerStyle = .capsule
    config.baseBackgroundColor = green
    config.baseForegroundColor = .white
    config.image = UIImage(named: "catalog-add")?.withRenderingMode(.alwaysOriginal)
    config.imagePadding = 8
    config.title = "记一批"
    config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { input in
      var output = input
      output.font = .systemFont(ofSize: 18, weight: .bold)
      return output
    }
    config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 18, bottom: 8, trailing: 26)
    let control = UIButton(
      configuration: config,
      primaryAction: UIAction { [weak self] _ in
        guard let self, let item = self.book.item(self.key) else { return }
        self.editBatch(item, nil)
      })
    control.layer.shadowColor = green.cgColor
    control.layer.shadowOpacity = 0.28
    control.layer.shadowOffset = CGSize(width: 0, height: 5)
    control.layer.shadowRadius = 9
    control.translatesAutoresizingMaskIntoConstraints = false
    return control
  }()

  override func viewDidLoad() {
    super.viewDidLoad()
    view.addSubview(recordButton)
    NSLayoutConstraint.activate([
      recordButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      recordButton.bottomAnchor.constraint(
        equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
      recordButton.heightAnchor.constraint(equalToConstant: 56),
      recordButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 158),
    ])
  }

  override func drawPage() {
    guard let item = book.item(key) else { return }
    recordButton.isHidden = item.parts.isEmpty
    scroll.contentInset.bottom = recordButton.isHidden ? 0 : 80
    title = item.name
    navigationItem.backButtonDisplayMode = .minimal
    let edit = UIBarButtonItem(
      image: UIImage(systemName: "square.and.pencil"),
      primaryAction: UIAction { [weak self] _ in
        let editor = Editor()
        editor.original = item
        editor.kind = item.kind
        self?.push(editor, "编辑" + item.kind.rawValue)
      })
    edit.accessibilityLabel = "编辑" + item.name
    #if DEBUG
      let remove = UIBarButtonItem(
        image: UIImage(systemName: "trash"),
        primaryAction: UIAction { [weak self] _ in
          self?.confirmDeletion(item)
        })
      remove.accessibilityLabel = "删除" + item.name
      remove.tintColor = coral
      navigationItem.rightBarButtonItems = [edit, remove]
    #else
      navigationItem.rightBarButtonItem = edit
    #endif

    let cost = book.cost(item.id)
    add(summary(item, cost: cost))
    if !item.parts.isEmpty {
      add(recipe(item))
    }
    if !item.parts.isEmpty || !item.batches.isEmpty {
      history(item)
    }
  }

  #if DEBUG
    private func confirmDeletion(_ item: Item) {
      let affected = book.items.filter { $0.parts.contains(item.id) }.map(\.name)
      let note =
        affected.isEmpty
        ? "已记录的营业数据会保留。" : "也会从以下配方移除该食材，原制作记录保留。\n" + affected.joined(separator: "、")
      let dialog = UIAlertController(
        title: "删除「" + item.name + "」？", message: note, preferredStyle: .alert)
      dialog.addAction(UIAlertAction(title: "取消", style: .cancel))
      dialog.addAction(
        UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
          guard let self else { return }
          if self.write({ $0.deleteItem(item) }) { self.back() }
        })
      present(dialog, animated: true)
    }
  #endif

  private func amount(_ cents: Double?) -> String {
    cents.map { "¥" + yuan($0, precision: 4) } ?? "待记录"
  }

  private func column(_ views: UIView...) -> UIStackView {
    let box = UIStackView(arrangedSubviews: views)
    box.axis = .vertical
    box.spacing = 5
    return box
  }

  private func summary(_ item: Item, cost: Double?) -> UIView {
    let isSushi = item.kind == .sushi
    let art = thumbnail(item, side: isSushi ? 108 : 82)
    art.transform = CGAffineTransform(rotationAngle: -0.065)
    let heading = isSushi ? "单个定价" : "每" + item.unit + "成本"
    let number = isSushi ? money(item.price) : amount(cost)
    let price = label(number, 30, coral)
    price.numberOfLines = 1
    price.adjustsFontSizeToFitWidth = true
    price.minimumScaleFactor = 0.5
    price.font = .monospacedDigitSystemFont(ofSize: 30, weight: .bold)
    let facts = column(label(heading, 14, muted), price)
    if isSushi {
      facts.addArrangedSubview(label("食材成本  " + amount(cost), 15, ink))
      if let cost {
        facts.addArrangedSubview(label("扣食材后  " + amount(Double(item.price) - cost), 14, green))
      }
    } else if item.parts.isEmpty {
      facts.addArrangedSubview(
        label(money(item.price) + " / " + decimal(item.size) + item.unit, 14, ink))
      if item.kind == .pack {
        facts.addArrangedSubview(label("每客默认 " + String(item.perGuest) + item.unit, 14))
        if item.price == 0 { price.text = "待定价" }
      }
    } else {
      facts.addArrangedSubview(label("自制食材", 14))
    }
    let line = row(art, facts)
    line.spacing = 20
    let box = card(line)
    box.backgroundColor = UIColor(red: 1, green: 0.94, blue: 0.81, alpha: 1)
    box.layer.cornerRadius = 24
    return box
  }

  private func recipe(_ item: Item) -> UIView {
    let samples = item.samples
    let portion = item.kind == .sushi ? "单个配方" : "每" + item.unit + "配方"
    let note =
      samples.isEmpty ? "用量待记录" : "取 \(samples.count) 批 · \(item.production) \(item.unit) 的平均值"
    let hint = label(note, 12, muted)
    hint.textAlignment = .right
    let box = card(row(label(portion, 19, ink), hint))
    box.spacing = 10
    for id in item.parts {
      guard let part = book.item(id) else { continue }
      let separator = UIView()
      separator.backgroundColor = green.withAlphaComponent(0.09)
      separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
      box.addArrangedSubview(separator)
      let quantity =
        samples.isEmpty ? "— " + part.unit : decimal(item.average(id)) + " " + part.unit
      let text = column(label(part.name, 17), label(quantity, 14, muted))
      let cost = label(amount(book.portionCost(id, in: item)), 16, ink)
      cost.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
      cost.setContentHuggingPriority(.required, for: .horizontal)
      cost.setContentCompressionResistancePriority(.required, for: .horizontal)
      cost.textAlignment = .right
      let line = row(thumbnail(part, side: 44), text, cost)
      line.spacing = 12
      box.addArrangedSubview(line)
    }
    return box
  }

  private func history(_ item: Item) {
    add(label("制作记录", 19, ink))
    if item.batches.isEmpty {
      add(label("记下第一批的产量和用料，就能估算单个成本。", 14, muted))
    } else if item.samples.isEmpty && !item.parts.isEmpty {
      add(label("当前配方还没有可用记录，记一批后更新成本。", 14, muted))
    }
    for index in item.batches.indices.sorted(by: { item.batches[$0].date > item.batches[$1].date })
    {
      let sample = item.batches[index]
      let matches = item.matchesRecipe(sample)
      let ids = matches ? item.parts : sample.used.keys.sorted()
      let text = ids.compactMap { id in
        book.historicalItem(id).map { $0.name + " " + decimal(sample.used[id] ?? 0) + $0.unit }
      }.joined(separator: "　")
      let date = sample.date.formatted(.dateTime.year().month(.twoDigits).day().hour().minute())
      let status = !matches ? "旧配方" : sample.enabled ? "" : "已排除"
      let options = UIButton(type: .system)
      options.setImage(UIImage(systemName: "ellipsis"), for: .normal)
      options.accessibilityLabel = date + " 制作记录操作"
      options.widthAnchor.constraint(equalToConstant: 44).isActive = true
      options.heightAnchor.constraint(equalToConstant: 44).isActive = true
      var actions = [
        UIAction(title: "修正记录", image: UIImage(systemName: "pencil")) { [weak self] _ in
          self?.editBatch(item, index)
        }
      ]
      if matches {
        actions.append(
          UIAction(
            title: sample.enabled ? "排除样本" : "恢复样本",
            image: UIImage(systemName: sample.enabled ? "minus.circle" : "arrow.uturn.backward")
          ) { [weak self] _ in
            guard let self else { return }
            if self.write({ db in
              if let k = db.items.firstIndex(where: { $0.id == item.id }) {
                db.items[k].batches[index].enabled.toggle()
              }
            }) {
              self.refresh()
            }
          })
      }
      #if DEBUG
        actions.append(
          UIAction(title: "删除记录", image: UIImage(systemName: "trash"), attributes: .destructive) {
            [weak self] _ in
            self?.alert("删除这条制作记录并重新计算成本？") { [weak self] in
              guard let self else { return }
              if self.write({ db in
                if let k = db.items.firstIndex(where: { $0.id == item.id }) {
                  db.items[k].batches.remove(at: index)
                }
              }) {
                self.refresh()
              }
            }
          })
      #endif
      options.menu = UIMenu(children: actions)
      options.showsMenuAsPrimaryAction = true
      let heading = row(
        label(date, 14, muted), label(String(sample.yield) + " " + item.unit, 17), options)
      let record = card(heading, label(text, 14, muted))
      record.spacing = 3
      record.layoutMargins = UIEdgeInsets(top: 2, left: 14, bottom: 13, right: 10)
      if !status.isEmpty { record.addArrangedSubview(label(status, 13, coral)) }
      add(record)
    }
  }
}
