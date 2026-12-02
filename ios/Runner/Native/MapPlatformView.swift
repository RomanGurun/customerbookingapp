import Flutter
import MapKit
import UIKit

/// Registers `com.serveeasy/map` so Dart can embed a real MKMapView.
final class MapViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: NSObject<FlutterBinaryMessenger>

  init(messenger: NSObject<FlutterBinaryMessenger>) {
    self.messenger = messenger
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    MapPlatformView(frame: frame, arguments: args)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

final class MapPlatformView: NSObject, FlutterPlatformView {
  private let container = UIView()
  private let mapView = MKMapView()

  init(frame: CGRect, arguments: Any?) {
    super.init()

    container.frame = frame
    container.backgroundColor = .systemBackground
    mapView.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(mapView)
    NSLayoutConstraint.activate([
      mapView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      mapView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      mapView.topAnchor.constraint(equalTo: container.topAnchor),
      mapView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
    ])

    let arguments = arguments as? [String: Any]
    let latitude = Self.double(arguments?["lat"]) ?? 51.5072
    let longitude = Self.double(arguments?["lng"]) ?? -0.1276
    let center = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    let region = MKCoordinateRegion(
      center: center,
      latitudinalMeters: 3000,
      longitudinalMeters: 3000
    )
    mapView.setRegion(region, animated: false)

    let annotation = MKPointAnnotation()
    annotation.coordinate = center
    annotation.title = arguments?["title"] as? String ?? "Provider location"
    mapView.addAnnotation(annotation)
  }

  func view() -> UIView {
    container
  }

  private static func double(_ value: Any?) -> Double? {
    if let number = value as? NSNumber {
      return number.doubleValue
    }
    if let value = value as? Double {
      return value
    }
    return nil
  }
}
