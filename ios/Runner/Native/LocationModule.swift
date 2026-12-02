import CoreLocation
import Flutter
import Foundation

/// Thin Core Location wrapper. It returns `[lat, lng]` or a typed FlutterError;
/// all sorting/business rules stay in Dart.
final class LocationModule: NSObject, CLLocationManagerDelegate {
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

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "currentLocation" else {
      result(FlutterMethodNotImplemented)
      return
    }
    Task { @MainActor in
      do {
        let coordinate = try await currentCoordinate()
        result([coordinate.latitude, coordinate.longitude])
      } catch {
        result(error.asFlutterError)
      }
    }
  }

  private func currentCoordinate() async throws -> CLLocationCoordinate2D {
    try await ensureAuthorization()
    manager.startUpdatingLocation()

    return try await withCheckedThrowingContinuation { continuation in
      locationContinuation = continuation
      let work = DispatchWorkItem { [weak self] in
        self?.finish(with: ErrorCode.unavailable)
      }
      timeoutWork = work
      DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }
  }

  private func ensureAuthorization() async throws {
    switch manager.authorizationStatus {
    case .authorizedWhenInUse, .authorizedAlways:
      return

    case .notDetermined:
      let status = await withCheckedContinuation { continuation in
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

  private func finish(with coordinate: CLLocationCoordinate2D) {
    finish(with: .success(coordinate))
  }

  private func finish(with error: Error) {
    finish(with: .failure(error))
  }

  private func finish(with result: Result<CLLocationCoordinate2D, Error>) {
    timeoutWork?.cancel()
    timeoutWork = nil
    manager.stopUpdatingLocation()

    let continuation = locationContinuation
    locationContinuation = nil
    switch result {
    case .success(let coordinate):
      continuation?.resume(returning: coordinate)
    case .failure(let error):
      continuation?.resume(throwing: error)
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    let continuation = authorizationContinuation
    authorizationContinuation = nil
    continuation?.resume(returning: manager.authorizationStatus)
  }

  func locationManager(
    _ manager: CLLocationManager,
    didChangeAuthorization status: CLAuthorizationStatus
  ) {
    let continuation = authorizationContinuation
    authorizationContinuation = nil
    continuation?.resume(returning: status)
  }

  func locationManager(
    _ manager: CLLocationManager,
    didUpdateLocations locations: [CLLocation]
  ) {
    guard let location = locations.last else { return }
    finish(with: location.coordinate)
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    finish(with: NativeModuleError(
      code: "LOCATION_UNAVAILABLE",
      message: error.localizedDescription
    ))
  }
}
