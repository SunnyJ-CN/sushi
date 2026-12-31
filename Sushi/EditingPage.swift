import UIKit

class EditingPage: Page, UIGestureRecognizerDelegate {
  private var formName = ""
  private var hasChanges: (() -> Bool)?
  private var saveAndExit: (() -> Void)?
  private var changed: Bool { hasChanges?() ?? false }
  var isTrackingDraft: Bool { hasChanges != nil }

  // Capture defaults once. Rebuilding rows after a picker or a nested editor must not
  // turn the current unsaved values into the baseline.
  func trackDraft<Value: Equatable>(
    _ name: String, read: @escaping () -> Value, save: @escaping () -> Void
  ) {
    guard !isTrackingDraft else { return }
    let original = read()
    formName = name
    hasChanges = { original != read() }
    saveAndExit = save
    navigationItem.backAction = UIAction { [weak self] _ in self?.requestExit() }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    let swipe = UIPanGestureRecognizer(target: self, action: #selector(swipedBack))
    swipe.delegate = self
    swipe.maximumNumberOfTouches = 1
    view.addGestureRecognizer(swipe)
    navigationController?.interactivePopGestureRecognizer?.require(toFail: swipe)
    #if compiler(>=6.2)
      if #available(iOS 26.0, *) {
        navigationController?.interactiveContentPopGestureRecognizer?.require(toFail: swipe)
      }
    #endif
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch)
    -> Bool
  {
    guard changed else { return false }
    let x = touch.location(in: view).x
    if x < 32 { return true }
    if #available(iOS 26.0, *) {
      var target = touch.view
      while let current = target {
        if current is UIControl { return false }
        target = current.superview
      }
      return true
    }
    return false
  }

  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
    let v = pan.velocity(in: view)
    return v.x > abs(v.y) && changed
  }

  @objc private func swipedBack(_ pan: UIPanGestureRecognizer) {
    guard pan.state == .ended else { return }
    if pan.translation(in: view).x > 40 || pan.velocity(in: view).x > 350 { requestExit() }
  }

  override func accessibilityPerformEscape() -> Bool {
    requestExit()
    return true
  }

  private func requestExit() {
    guard presentedViewController == nil else { return }
    view.endEditing(true)
    guard changed else {
      back()
      return
    }
    let prompt = UIAlertController(
      title: self.formName + "尚未保存", message: "要保存这次修改吗？", preferredStyle: .alert)
    prompt.addAction(
      UIAlertAction(title: "保存并退出", style: .default) { [weak self] _ in
        self?.saveAndExit?()
      })
    prompt.addAction(
      UIAlertAction(title: "放弃修改", style: .destructive) { [weak self] _ in
        self?.back()
      })
    prompt.addAction(UIAlertAction(title: "继续编辑", style: .cancel))
    present(prompt, animated: true)
  }

}
