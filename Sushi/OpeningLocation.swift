#if !DEBUG
  import CoreLocation
  import UIKit

  // Each opening requests one fix. Address lookup gets its own deadline.
  final class OpeningLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var timeout: DispatchWorkItem?
    private var result: Shift.Position?
    private var completion: ((Shift.Position?, String?) -> Void)?
    private var requested = false

    func start(position: Shift.Position?, completion: @escaping (Shift.Position?, String?) -> Void)
    {
      self.completion = completion
      if let position {
        result = position
        resolve(CLLocation(latitude: position.latitude, longitude: position.longitude))
        return
      }
      manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
      manager.delegate = self
      if manager.authorizationStatus == .notDetermined {
        manager.requestWhenInUseAuthorization()
      } else {
        locationManagerDidChangeAuthorization(manager)
      }
    }

    private func deadline(_ seconds: Double) {
      timeout?.cancel()
      let work = DispatchWorkItem { [weak self] in self?.finish(nil) }
      timeout = work
      DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
      guard completion != nil else { return }
      switch manager.authorizationStatus {
      case .notDetermined: return
      case .authorizedAlways, .authorizedWhenInUse:
        guard !requested else { return }
        requested = true
        deadline(20)
        manager.requestLocation()
      default:
        finish(nil)
      }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
      guard completion != nil, result == nil,
        let location = locations.last(where: {
          $0.horizontalAccuracy >= 0 && abs($0.timestamp.timeIntervalSinceNow) <= 30
            && CLLocationCoordinate2DIsValid($0.coordinate)
        })
      else { return }
      manager.delegate = nil
      result = Shift.Position(
        latitude: location.coordinate.latitude,
        longitude: location.coordinate.longitude, accuracy: location.horizontalAccuracy)
      resolve(location)
    }

    private func resolve(_ location: CLLocation) {
      deadline(15)
      geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "zh_CN")) {
        [weak self] places, _ in
        let venue = places?.lazy.compactMap { address in
          Shift.venueName(
            city: address.locality, district: address.subLocality,
            street: address.thoroughfare, number: address.subThoroughfare,
            point: address.areasOfInterest?.first, name: address.name)
        }.first
        self?.finish(venue)
      }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
      if result == nil { finish(nil) }
    }
    private func finish(_ name: String?) {
      guard let callback = completion else { return }
      completion = nil
      manager.delegate = nil
      timeout?.cancel()
      geocoder.cancelGeocode()
      callback(result, name)
    }
  }

  extension Stall {
    func locate(_ id: String) {
      guard let shift = book.active, shift.id == id, locationRequests[id] == nil else { return }
      let request = OpeningLocation()
      locationRequests[id] = request
      openingLabel?.text = shift.openingInfo(pending: true)
      configureActions(shift, loads: shift.available(editing: nil))
      request.start(position: shift.position) { [weak self] position, place in
        guard let self else { return }
        locationRequests[id] = nil
        if let position {
          var latest = book
          guard latest.setLocation(for: id, position: position, place: place) else { return }
          do {
            try Journal.shared.save(latest)
          } catch {
            if let current = book.active, current.id == id {
              openingLabel?.text = "地点保存失败，可在更多菜单重试"
              configureActions(current, loads: current.available(editing: nil))
            }
            return
          }
        }
        guard let current = book.active, current.id == id else { return }
        openingLabel?.text = current.openingInfo()
        configureActions(current, loads: current.available(editing: nil))
        if let closing = navigationController?.topViewController as? Closing, closing.shift.id == id
        {
          closing.shift.position = current.position
          closing.shift.place = current.place
          closing.venueLabel.text = current.venue
        }
      }
    }
  }
#endif
