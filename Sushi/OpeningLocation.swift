#if !DEBUG
  import CoreLocation
  import UIKit

  // One request per opening. Do not follow the vendor during the shift.
  final class OpeningLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var timeout: DispatchWorkItem?
    private var result: Shift.Position?
    private var completion: ((Shift.Position?, String) -> Void)?
    private var requested = false

    func start(_ completion: @escaping (Shift.Position?, String) -> Void) {
      self.completion = completion
      manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
      manager.delegate = self
      if manager.authorizationStatus == .notDetermined {
        manager.requestWhenInUseAuthorization()
      } else {
        locationManagerDidChangeAuthorization(manager)
      }
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
      guard completion != nil else { return }
      switch manager.authorizationStatus {
      case .notDetermined: return
      case .authorizedAlways, .authorizedWhenInUse:
        guard !requested else { return }
        requested = true
        let work = DispatchWorkItem { [weak self] in self?.finish() }
        timeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: work)
        manager.requestLocation()
      default:
        finish("未获定位权限，可在系统设置中允许使用期间定位。")
      }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
      guard completion != nil, result == nil,
        let location = locations.last(where: {
          $0.horizontalAccuracy >= 0 && abs($0.timestamp.timeIntervalSinceNow) <= 30
            && CLLocationCoordinate2DIsValid($0.coordinate)
        })
      else { return }
      result = Shift.Position(
        latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
        accuracy: location.horizontalAccuracy)
      geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "zh_CN")) {
        [weak self] places, _ in
        let address = places?.first
        self?.finish(address?.name ?? address?.thoroughfare ?? "")
      }
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish() }
    private func finish(_ place: String = "") {
      let callback = completion
      cancel()
      callback?(result, place.isEmpty ? (result?.coordinates ?? "未能获取当前位置。") : place)
    }
    func cancel() {
      completion = nil
      manager.delegate = nil
      manager.stopUpdatingLocation()
      timeout?.cancel()
      geocoder.cancelGeocode()
    }
  }

  extension Stall {
    func stopLocating() {
      locationRequest?.cancel()
      locationRequest = nil
      scroll.isUserInteractionEnabled = true
      title = "开始出摊"
    }
    func locate(_ shift: Shift) {
      guard locationRequest == nil else { return }
      let request = OpeningLocation()
      locationRequest = request
      scroll.isUserInteractionEnabled = false
      title = "正在定位…"
      request.start { [weak self] position, description in
        guard let self else { return }
        self.stopLocating()
        var next = shift
        if let position {
          next.position = position
          next.place = description
          self.openStall(next)
          return
        }
        let dialog = UIAlertController(
          title: "无法记录地点", message: description, preferredStyle: .alert)
        dialog.addAction(
          UIAlertAction(title: "重试", style: .default) { [weak self] _ in self?.locate(shift) })
        dialog.addAction(
          UIAlertAction(title: "不记录地点，继续出摊", style: .default) { [weak self] _ in
            next.place = "未定位"
            self?.openStall(next)
          })
        dialog.addAction(UIAlertAction(title: "取消", style: .cancel))
        self.present(dialog, animated: true)
      }
    }
  }
#endif
