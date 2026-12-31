import UIKit

extension Editor {
  func recipeEditor() {
    let addPart = UIButton(type: .system)
    addPart.setImage(
      UIImage(named: "catalog-add")?.withRenderingMode(.alwaysOriginal), for: .normal)
    addPart.accessibilityLabel = "添加原料"
    addPart.widthAnchor.constraint(equalToConstant: 44).isActive = true
    addPart.heightAnchor.constraint(equalToConstant: 44).isActive = true
    addPart.addAction(UIAction { [weak self] _ in self?.chooseIngredient() }, for: .touchUpInside)
    add(row(label(kind == .sushi ? "寿司配方" : "自制配方（选填）", 19), addPart))
    let box = card()
    box.spacing = 6
    if parts.isEmpty {
      box.addArrangedSubview(button("选择原料") { [weak self] in self?.chooseIngredient() })
    }
    for id in parts {
      guard let part = book.item(id) else { continue }
      let remove = UIButton(type: .system)
      remove.setImage(UIImage(systemName: "minus.circle.fill"), for: .normal)
      remove.tintColor = coral
      remove.accessibilityLabel = "移除" + part.name
      remove.widthAnchor.constraint(equalToConstant: 44).isActive = true
      remove.heightAnchor.constraint(equalToConstant: 44).isActive = true
      remove.addAction(
        UIAction { [weak self] _ in
          self?.parts.removeAll { $0 == id }
          self?.refresh()
        }, for: .touchUpInside)
      let name = label(part.name, 16)
      name.lineBreakMode = .byWordWrapping
      name.setContentCompressionResistancePriority(.required, for: .vertical)
      box.addArrangedSubview(row(thumbnail(part, side: 40), name, remove))
    }
    if let original, !original.batches.isEmpty, Set(original.parts) != Set(parts) {
      box.addArrangedSubview(label("保留历史记录，仅用配方一致的批次计算成本。", 13, coral))
    }
    add(box)
  }

  private func chooseIngredient() {
    view.endEditing(true)
    let chooser = IngredientPicker()
    chooser.items = book.items.filter {
      $0.kind == .food && $0.id != original?.id && !parts.contains($0.id)
    }
    chooser.choose = { [weak self] item in
      self?.parts.append(item.id)
      self?.refresh()
    }
    chooser.create = { [weak self] in
      let editor = Editor()
      editor.kind = .food
      editor.onCreated = { [weak self] item in self?.parts.append(item.id) }
      self?.push(editor, "新建食材")
    }
    let nav = UINavigationController(rootViewController: chooser)
    nav.sheetPresentationController?.detents = [.medium(), .large()]
    nav.sheetPresentationController?.prefersGrabberVisible = true
    present(nav, animated: true)
  }
}

private final class IngredientPicker: UITableViewController, UISearchResultsUpdating {
  var items = [Item]()
  var choose: ((Item) -> Void)?
  var create: (() -> Void)?
  private var visible = [Item]()
  private let search = UISearchController(searchResultsController: nil)

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "添加原料"
    tableView.backgroundColor = paper
    tableView.rowHeight = UITableView.automaticDimension
    tableView.estimatedRowHeight = 68
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      title: "新建食材",
      primaryAction: UIAction { [weak self] _ in
        guard let self else { return }
        self.navigationController?.presentingViewController?.dismiss(animated: true, completion: self.create)
      })
    search.obscuresBackgroundDuringPresentation = false
    search.searchBar.placeholder = "搜索食材"
    search.searchResultsUpdater = self
    navigationItem.searchController = search
    navigationItem.hidesSearchBarWhenScrolling = false
    definesPresentationContext = true
    updateSearchResults(for: search)
  }
  func updateSearchResults(for searchController: UISearchController) {
    let q = searchController.searchBar.text ?? ""
    visible = items.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) }
    let empty = label("没有可选的食材，点右上角新建。", 15)
    empty.textAlignment = .center
    tableView.backgroundView = visible.isEmpty ? empty : nil
    tableView.reloadData()
  }
  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    visible.count
  }
  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath)
    -> UITableViewCell
  {
    let cell =
      tableView.dequeueReusableCell(withIdentifier: "food")
      ?? UITableViewCell(style: .default, reuseIdentifier: "food")
    let item = visible[indexPath.row]
    var content = cell.defaultContentConfiguration()
    content.image = Artwork.ingredient.image(item.id, name: item.name)
    content.imageProperties.maximumSize = CGSize(width: 40, height: 40)
    content.imageProperties.reservedLayoutSize = CGSize(width: 40, height: 40)
    content.directionalLayoutMargins = .init(top: 12, leading: 16, bottom: 12, trailing: 8)
    content.prefersSideBySideTextAndSecondaryText = false
    content.textToSecondaryTextVerticalPadding = 4
    content.textProperties.numberOfLines = 0
    content.textProperties.lineBreakMode = .byWordWrapping
    content.secondaryTextProperties.numberOfLines = 0
    content.secondaryTextProperties.lineBreakMode = .byWordWrapping
    content.text = item.name
    content.textProperties.color = green
    content.secondaryText =
      Journal.shared.book.cost(item.id).map { "¥" + yuan($0, precision: 4) + " / " + item.unit }
      ?? "待记录"
    cell.contentConfiguration = content
    cell.backgroundColor = paper
    cell.accessoryView = UIImageView(image: UIImage(systemName: "plus.circle"))
    return cell
  }
  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    let item = visible[indexPath.row]
    tableView.isUserInteractionEnabled = false
    navigationController?.presentingViewController?.dismiss(animated: true) { [choose] in choose?(item) }
  }
}
