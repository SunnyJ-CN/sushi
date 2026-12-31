import UIKit

@main class App: UIResponder, UIApplicationDelegate {
  func application(
    _ application: UIApplication, configurationForConnecting session: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    let config = UISceneConfiguration(name: nil, sessionRole: session.role)
    config.delegateClass = Window.self
    return config
  }
}
class Window: UIResponder, UIWindowSceneDelegate, UIGestureRecognizerDelegate {
  @objc private func dismissKeyboard() {
    window?.endEditing(true)
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch)
    -> Bool
  {
    var current = touch.view
    while let view = current {
      if view is UIControl || view is UITextView || view is UISearchBar { return false }
      current = view.superview
    }
    return true
  }

  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool {
    true
  }

  var window: UIWindow?
  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions
  ) {
    guard let scene = scene as? UIWindowScene else { return }
    let w = UIWindow(windowScene: scene)
    w.overrideUserInterfaceStyle = .light
    w.tintColor = green
    let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
    tap.delegate = self
    tap.cancelsTouchesInView = false
    tap.delaysTouchesEnded = false
    w.addGestureRecognizer(tap)
    w.rootViewController = Tabs()
    window = w
    w.makeKeyAndVisible()
  }
}
let green = UIColor(red: 0.16, green: 0.36, blue: 0.29, alpha: 1)
let coral = UIColor(red: 0.76, green: 0.29, blue: 0.19, alpha: 1)
let paper = UIColor(red: 1, green: 0.98, blue: 0.94, alpha: 1)
class Tabs: UITabBarController, UITabBarControllerDelegate {
  private let stallEntry = UIViewController()
  private let stallNavigation = UINavigationController(rootViewController: Stall())

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    stallEntry.navigationController?.tabBarItem.title =
      Journal.shared.book.active == nil ? "开始出摊" : "回到摊位"
  }

  func tabBarController(
    _ tabBarController: UITabBarController, shouldSelect viewController: UIViewController
  ) -> Bool {
    guard viewController === stallEntry.navigationController else { return true }
    guard presentedViewController == nil else { return false }
    stallNavigation.modalPresentationStyle = .fullScreen
    stallNavigation.modalTransitionStyle = .coverVertical
    present(stallNavigation, animated: true)
    return false
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    let names = ["寿司", "食材", "开始出摊", "耗材", "数据"]
    let icons = ["tab-sushi", "tab-food", "tab-stall", "tab-pack", "tab-data"]
    delegate = self
    let pages: [UIViewController] = [
      Catalog(.sushi), Catalog(.food), stallEntry, Catalog(.pack), Dashboard(),
    ]
    viewControllers = pages.enumerated().map { i, p in
      p.title = names[i]
      let nav = UINavigationController(rootViewController: p)
      let icon = UIImage(named: icons[i])?.withRenderingMode(.alwaysOriginal)
      let item = UITabBarItem(title: names[i], image: icon, tag: i)
      item.setTitleTextAttributes([.foregroundColor: green.withAlphaComponent(0.7)], for: .normal)
      item.setTitleTextAttributes(
        [.foregroundColor: green, .font: UIFont.boldSystemFont(ofSize: 11)], for: .selected)
      nav.tabBarItem = item
      return nav
    }
    tabBar.backgroundColor = paper
  }
}
func label(_ text: String, _ size: CGFloat = 15, _ color: UIColor = green) -> UILabel {
  let l = UILabel()
  l.text = text
  l.numberOfLines = 0
  l.textColor = color
  l.font = UIFont.systemFont(ofSize: size, weight: size >= 17 ? .bold : .medium)
  return l
}
func button(_ title: String, _ primary: Bool = false, _ action: @escaping () -> Void) -> UIButton {
  var cfg = UIButton.Configuration.filled()
  cfg.title = title
  cfg.cornerStyle = .large
  cfg.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 9, bottom: 8, trailing: 9)
  cfg.baseBackgroundColor = primary ? green : green.withAlphaComponent(0.09)
  cfg.baseForegroundColor = primary ? .white : green
  let b = UIButton(configuration: cfg, primaryAction: UIAction { _ in action() })
  b.titleLabel?.adjustsFontSizeToFitWidth = true
  b.heightAnchor.constraint(greaterThanOrEqualToConstant: primary ? 54 : 44).isActive = true
  return b
}
func row(_ views: UIView...) -> UIStackView {
  let s = UIStackView(arrangedSubviews: views)
  s.spacing = 7
  s.alignment = .center
  return s
}
func card(_ views: UIView...) -> UIStackView {
  let s = UIStackView(arrangedSubviews: views)
  s.axis = .vertical
  s.spacing = 10
  s.backgroundColor = .white
  s.layer.cornerRadius = 18
  s.layer.cornerCurve = .continuous
  s.layer.borderColor = UIColor.brown.withAlphaComponent(0.10).cgColor
  s.layer.borderWidth = 0.8
  s.isLayoutMarginsRelativeArrangement = true
  s.layoutMargins = UIEdgeInsets(top: 15, left: 14, bottom: 15, right: 14)
  return s
}
func field(_ hint: String, _ value: String = "", numeric: Bool = false) -> UITextField {
  let f = UITextField()
  f.placeholder = hint
  f.text = value
  f.borderStyle = .roundedRect
  f.keyboardType = numeric ? .decimalPad : .default
  f.returnKeyType = .done
  f.addAction(UIAction { [weak f] _ in f?.resignFirstResponder() }, for: .editingDidEndOnExit)
  f.heightAnchor.constraint(equalToConstant: 44).isActive = true
  return f
}
extension UITextField {
  var entry: String { (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
  var number: Double { Double(entry) ?? -1 }
}
class Page: UIViewController {
  var hidesNavigationBar: Bool { false }
  let list = UIStackView()
  func makeScrollView() -> UIScrollView { UIScrollView() }
  private(set) lazy var scroll = makeScrollView()
  let dock = UIStackView()
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = paper
    let dots = UIGraphicsImageRenderer(size: CGSize(width: 18, height: 18)).image { context in
      green.withAlphaComponent(0.10).setFill()
      context.cgContext.fillEllipse(in: CGRect(x: 8, y: 8, width: 1.6, height: 1.6))
    }
    scroll.backgroundColor = UIColor(patternImage: dots)
    list.axis = .vertical
    list.spacing = 14
    view.addSubview(dock)
    let minimum = dock.heightAnchor.constraint(equalToConstant: 0)
    minimum.priority = .fittingSizeLevel
    minimum.isActive = true
    dock.axis = .vertical
    dock.spacing = 5
    dock.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(scroll)
    scroll.keyboardDismissMode = .onDrag
    scroll.translatesAutoresizingMaskIntoConstraints = false
    let g = view.safeAreaLayoutGuide
    let c = scroll.contentLayoutGuide
    NSLayoutConstraint.activate([
      scroll.topAnchor.constraint(equalTo: g.topAnchor),
      scroll.bottomAnchor.constraint(equalTo: dock.topAnchor),
      dock.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 14),
      dock.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -14),
      dock.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
      dock.heightAnchor.constraint(greaterThanOrEqualToConstant: 0),
      scroll.leftAnchor.constraint(equalTo: g.leftAnchor),
      scroll.rightAnchor.constraint(equalTo: g.rightAnchor),
    ])
    if scroll is UITableView { return }
    scroll.addSubview(list)
    list.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      list.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -28),
      list.leftAnchor.constraint(equalTo: c.leftAnchor, constant: 14),
      list.rightAnchor.constraint(equalTo: c.rightAnchor, constant: -14),
      list.topAnchor.constraint(equalTo: c.topAnchor, constant: 14),
      list.bottomAnchor.constraint(equalTo: c.bottomAnchor, constant: -32),
    ])
  }
  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    navigationController?.setNavigationBarHidden(hidesNavigationBar, animated: animated)
    refresh()
  }
  func refresh() {
    dock.arrangedSubviews.forEach { $0.removeFromSuperview() }
    list.arrangedSubviews.forEach { $0.removeFromSuperview() }
    drawPage()
  }
  func drawPage() {}
  func add(_ views: UIView...) { views.forEach(list.addArrangedSubview) }
  func push(_ p: UIViewController, _ title: String) {
    p.title = title
    p.hidesBottomBarWhenPushed = true
    navigationController?.pushViewController(p, animated: true)
  }
  func back() { navigationController?.popViewController(animated: true) }
  func alert(_ message: String, confirm: (() -> Void)? = nil) {
    let a = UIAlertController(title: message, message: nil, preferredStyle: .alert)
    if let confirm {
      a.addAction(UIAlertAction(title: "取消", style: .cancel))
      a.addAction(UIAlertAction(title: "确认", style: .default) { _ in confirm() })
    } else {
      a.addAction(UIAlertAction(title: "知道了", style: .default))
    }
    present(a, animated: true)
  }
}
