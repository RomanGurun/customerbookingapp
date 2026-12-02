import Flutter
import MapKit
import UIKit

/// Registers `com.serveeasy/map` so Dart can embed a real MKMapView.
final class MapViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    MapPlatformView(
      frame: frame,
      viewId: viewId,
      messenger: messenger,
      arguments: args
    )
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

/// A pin that carries the service id back to Dart.
final class ProviderAnnotation: NSObject, MKAnnotation {
  let providerId: String
  let title: String?
  let subtitle: String?
  var coordinate: CLLocationCoordinate2D

  init(
    providerId: String,
    title: String?,
    subtitle: String?,
    coordinate: CLLocationCoordinate2D
  ) {
    self.providerId = providerId
    self.title = title
    self.subtitle = subtitle
    self.coordinate = coordinate
    super.init()
  }
}

final class MapPlatformView: NSObject, FlutterPlatformView, MKMapViewDelegate {
  private let container = UIView()
  private let mapView = MKMapView()
  private let channel: FlutterMethodChannel

  init(
    frame: CGRect,
    viewId: Int64,
    messenger: FlutterBinaryMessenger,
    arguments: Any?
  ) {
    channel = FlutterMethodChannel(
      name: "com.serveeasy/map_\(viewId)",
      binaryMessenger: messenger
    )
    super.init()

    container.frame = frame
    container.backgroundColor = .systemBackground
    mapView.translatesAutoresizingMaskIntoConstraints = false
    mapView.delegate = self
    mapView.showsCompass = true
    mapView.showsUserLocation = true
    container.addSubview(mapView)
    NSLayoutConstraint.activate([
      mapView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      mapView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
      mapView.topAnchor.constraint(equalTo: container.topAnchor),
      mapView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
    ])

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "updatePins":
        self.apply(arguments: call.arguments)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    apply(arguments: arguments)
  }

  func view() -> UIView {
    container
  }

  deinit {
    channel.setMethodCallHandler(nil)
  }

  // MARK: - Pins

  private func apply(arguments: Any?) {
    guard let payload = arguments as? [String: Any] else { return }

    let fallback = CLLocationCoordinate2D(
      latitude: Self.double(payload["lat"]) ?? 27.7172,
      longitude: Self.double(payload["lng"]) ?? 85.3240
    )

    var annotations: [MKAnnotation] = []
    if let rawProviders = payload["providers"] as? [[String: Any]] {
      for raw in rawProviders {
        guard
          let latitude = Self.double(raw["lat"]),
          let longitude = Self.double(raw["lng"])
        else { continue }

        annotations.append(ProviderAnnotation(
          providerId: raw["id"] as? String ?? UUID().uuidString,
          title: raw["name"] as? String,
          subtitle: raw["subtitle"] as? String,
          coordinate: CLLocationCoordinate2D(
            latitude: latitude,
            longitude: longitude
          )
        ))
      }
    }

    if annotations.isEmpty {
      annotations.append(ProviderAnnotation(
        providerId: "center",
        title: payload["title"] as? String ?? "Provider location",
        subtitle: nil,
        coordinate: fallback
      ))
    }

    let existing = mapView.annotations.compactMap { $0 as? ProviderAnnotation }
    mapView.removeAnnotations(existing)
    mapView.addAnnotations(annotations)

    if annotations.count > 1 {
      mapView.showAnnotations(annotations, animated: false)
    } else if let first = annotations.first {
      mapView.setRegion(
        MKCoordinateRegion(
          center: first.coordinate,
          latitudinalMeters: 2500,
          longitudinalMeters: 2500
        ),
        animated: false
      )
    }
  }

  func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
    guard let provider = view.annotation as? ProviderAnnotation else { return }
    channel.invokeMethod("pinTapped", arguments: ["id": provider.providerId])
    mapView.deselectAnnotation(provider, animated: false)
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
