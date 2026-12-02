import Flutter
import Foundation
import UIKit
import UserNotifications

/// Single owner of all app-level Flutter channels. Registered once by AppDelegate.
final class NativeBridge: NSObject, FlutterStreamHandler, UNUserNotificationCenterDelegate {
  static let shared = NativeBridge()

  private let keychain = KeychainModule()
  private let location = LocationModule()
  private var channels: [FlutterMethodChannel] = []
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var pendingEvent: [String: Any]?

  private override init() {
    super.init()
  }

  func register(
    messenger: NSObject<FlutterBinaryMessenger>,
    registrar: NSObject<FlutterApplicationRegistrar>
  ) {
    let keychainChannel = FlutterMethodChannel(
      name: "com.serveeasy/keychain",
      binaryMessenger: messenger
    )
    keychainChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(
          code: "PLATFORM_ERROR",
          message: "Native bridge is unavailable",
          details: nil
        ))
        return
      }
      self.keychain.handle(call, result: result)
    }

    let locationChannel = FlutterMethodChannel(
      name: "com.serveeasy/location",
      binaryMessenger: messenger
    )
    locationChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(
          code: "PLATFORM_ERROR",
          message: "Native bridge is unavailable",
          details: nil
        ))
        return
      }
      self.location.handle(call, result: result)
    }

    let events = FlutterEventChannel(
      name: "com.serveeasy/events",
      binaryMessenger: messenger
    )
    events.setStreamHandler(self)
    eventChannel = events
    channels = [keychainChannel, locationChannel]

    registrar.registerViewFactory(
      MapViewFactory(messenger: messenger),
      withId: "com.serveeasy/map"
    )
  }

  func configureNotifications() {
    UNUserNotificationCenter.current().delegate = self
    UNUserNotificationCenter.current().requestAuthorization(
      options: [.alert, .badge, .sound]
    ) { _, _ in
      DispatchQueue.main.async {
        UIApplication.shared.registerForRemoteNotifications()
      }
    }
    UIApplication.shared.registerForRemoteNotifications()
  }

  func handle(url: URL) {
    var payload: [String: Any] = [
      "url": url.absoluteString,
      "kind": "booking",
    ]
    let components = url.pathComponents.filter { $0 != "/" }
    if let bookingId = components.first, !bookingId.isEmpty {
      payload["booking_id"] = bookingId
    }
    send("deep_link_opened", payload: payload)
  }

  func handle(remoteNotification userInfo: [AnyHashable: Any]) {
    send("notification_opened", payload: Self.flatten(userInfo))
  }

  private func send(_ type: String, payload: [String: Any]) {
    var event = payload
    event["native_event"] = type
    if let sink = eventSink {
      sink(event)
    } else {
      // Cached so a notification tapped before Dart subscribes is not lost.
      pendingEvent = event
    }
  }

  private static func flatten(_ userInfo: [AnyHashable: Any]) -> [String: Any] {
    var result: [String: Any] = [:]
    for (key, value) in userInfo {
      let stringKey = key as? String ?? String(describing: key)
      if let nested = value as? [AnyHashable: Any] {
        result[stringKey] = flatten(nested)
      } else {
        result[stringKey] = value
      }
    }
    return result
  }

  // MARK: - FlutterStreamHandler

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    if let pendingEvent = pendingEvent {
      events(pendingEvent)
      self.pendingEvent = nil
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  // MARK: - UNUserNotificationCenterDelegate

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    handle(remoteNotification: notification.request.content.userInfo)
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .sound, .badge])
    } else {
      completionHandler([.alert, .sound, .badge])
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let userInfo = response.notification.request.content.userInfo
    handle(remoteNotification: userInfo)
    if let link = userInfo["deep_link"] as? String, let url = URL(string: link) {
      handle(url: url)
    }
    completionHandler()
  }
}
