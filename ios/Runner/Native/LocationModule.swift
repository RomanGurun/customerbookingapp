import CoreLocation
import Flutter
import Foundation

/// Core Location wrapper with two entry points:
/// - `currentLocation` for a single fix (MethodChannel)
/// - a continuous stream for the nearby map (EventChannel)
///
/// Business rules stay in Dart. This module only owns permissions and updates.
final class LocationModule: NSObject, CLLocationManagerDelegate, FlutterStreamHandler {
  private enum ErrorCode {
    static let denied = NativeModuleError(
      code: "PERMISSION_DENIED",
      message: "Location access is disabled. Enable it in Settings."
    )
    static let unavailable = NativeModuleError(
      code: "LOCATION_UNAVAILABLE",
      message: "Location is unavailable right now"
    )
  }

  private let manager = CLLocationManager()
  private var authorizationContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
  private var locationContinuation: CheckedContinuation<CLLocationCoordinate2D, Error>?
  private var timeoutWork: DispatchWorkItem?
  private var eventSink: FlutterEventSink?
  private var isStreaming = false

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    manager.distanceFilter = 25
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "currentLocation":
      Task { @MainActor in
        do {
          let coordinate = try await currentCoordinate()
          result([coordinate.latitude, coordinate.longitude])
        } catch {
          result(error.asFlutterError)
        }
      }

    case "startUpdates":
      Task { @MainActor in
        do {
          try await ensureAuthorization()
          isStreaming = true
          manager.startUpdatingLocation()
          result(nil)
        } catch {
          result(error.asFlutterError)
        }
      }

    case "stopUpdates":
      stopUpdates()
      result(nil)

    case "authorizationStatus":
      result(statusString)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - One-shot fix

  private func currentCoordinate() async throws -> CLLocationCoordinate2D {
    try await ensureAuthorization()

    return try await withCheckedThrowingContinuation { continuation in
      locationContinuation = continuation
      manager.requestLocation()

      let work = DispatchWorkItem { [weak self] in
        self?.finishCurrent(with: .failure(ErrorCode.unavailable))
      }
      timeoutWork = work
      DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: work)
    }
  }

  private func ensureAuthorization() async throws {
    switch authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways:
      return

    case .notDetermined:
      let status = await withCheckedContinuation {
        (continuation: CheckedContinuation<CLAuthorizationStatus, Never>) in
        authorizationContinuation = continuation
        manager.requestWhenInUseAuthorization()
      }
      switch status {
      case .authorizedWhenInUse, .authorizedAlways:
        return
      default:
        throw ErrorCode.denied
      }

    case .denied, .restricted:
      throw ErrorCode.denied

    @unknown default:
      throw ErrorCode.denied
    }
  }

  private func finishCurrent(with result: Result<CLLocationCoordinate2D, Error>) {
    timeoutWork?.cancel()
    timeoutWork = nil

    let continuation = locationContinuation
    locationContinuation = nil
    switch result {
    case .success(let coordinate):
      continuation?.resume(returning: coordinate)
    case .failure(let error):
      continuation?.resume(throwing: error)
    }
  }

  // MARK: - Streaming

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events

    Task { @MainActor in
      do {
        try await ensureAuthorization()
        isStreaming = true
        manager.startUpdatingLocation()
      } catch {
        events(error.asFlutterError)
      }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    stopUpdates()
    return nil
  }

  private func stopUpdates() {
    isStreaming = false
    manager.stopUpdatingLocation()
  }

  // MARK: - CLLocationManagerDelegate

  @available(iOS 14.0, *)
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    handleAuthorizationChange()
  }

  func locationManager(
    _ manager: CLLocationManager,
    didChangeAuthorization status: CLAuthorizationStatus
  ) {
    handleAuthorizationChange()
  }

  private func handleAuthorizationChange() {
    let status = authorizationStatus

    if let continuation = authorizationContinuation {
      authorizationContinuation = nil
      continuation.resume(returning: status)
      return
    }

    guard isStreaming else { return }

    switch status {
    case .authorizedWhenInUse, .authorizedAlways:
      manager.startUpdatingLocation()
    case .denied, .restricted:
      stopUpdates()
      eventSink?(ErrorCode.denied.flutterError)
      eventSink = nil
    default:
      break
    }
  }

  func locationManager(
    _ manager: CLLocationManager,
    didUpdateLocations locations: [CLLocation]
  ) {
    guard let location = locations.last else { return }

    if locationContinuation != nil {
      finishCurrent(with: .success(location.coordinate))
      if !isStreaming {
        manager.stopUpdatingLocation()
      }
    }

    guard isStreaming else { return }
    eventSink?([
      "lat": location.coordinate.latitude,
      "lng": location.coordinate.longitude,
      "accuracy": location.horizontalAccuracy,
      "timestamp": location.timestamp.timeIntervalSince1970,
    ])
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    if locationContinuation != nil {
      finishCurrent(with: .failure(NativeModuleError(
        code: "LOCATION_UNAVAILABLE",
        message: error.localizedDescription
      )))
    }

    guard isStreaming else { return }
    eventSink?(NativeModuleError(
      code: "LOCATION_UNAVAILABLE",
      message: error.localizedDescription
    ).flutterError)
  }

  // MARK: - Helpers

  private var authorizationStatus: CLAuthorizationStatus {
    if #available(iOS 14.0, *) {
      return manager.authorizationStatus
    }
    return CLLocationManager.authorizationStatus()
  }

  private var statusString: String {
    switch authorizationStatus {
    case .notDetermined: return "notDetermined"
    case .restricted: return "restricted"
    case .denied: return "denied"
    case .authorizedAlways: return "authorizedAlways"
    case .authorizedWhenInUse: return "authorizedWhenInUse"
    @unknown default: return "unknown"
    }
  }
}
