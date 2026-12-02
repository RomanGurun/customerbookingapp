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
  private var locationEventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var pendingEvents: [[String: Any]] = []

  override init() {
    super.init()
  }

  func register(
    messenger: FlutterBinaryMessenger,
    registrar: FlutterPluginRegistrar
  ) {
    let keychainChannel = FlutterMethodChannel(
      name: "com.serveeasy/keychain",
      binaryMessenger: messenger
    )
    keychainChannel.setMethodCallHandler { [weak self] call, result in
      self?.keychain.handle(call, result: result)
    }

    let locationChannel = FlutterMethodChannel(
      name: "com.serveeasy/location",
      binaryMessenger: messenger
    )
    locationChannel.setMethodCallHandler { [weak self] call, result in
      self?.location.handle(call, result: result)
    }

    let notificationsChannel = FlutterMethodChannel(
      name: "com.serveeasy/notifications",
      binaryMessenger: messenger
    )
    notificationsChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleNotificationCall(call, result: result)
    }

    let events = FlutterEventChannel(
      name: "com.serveeasy/events",
      binaryMessenger: messenger
    )
    events.setStreamHandler(self)
    eventChannel = events

    let locationEvents = FlutterEventChannel(
      name: "com.serveeasy/location_updates",
      binaryMessenger: messenger
    )
    locationEvents.setStreamHandler(location)
    locationEventChannel = locationEvents

    registrar.register(
      MapViewFactory(messenger: messenger),
      withId: "com.serveeasy/map"
    )

    channels = [keychainChannel, locationChannel, notificationsChannel]
  }

  /// Installs the notification delegate and refreshes APNs registration if
  /// permission was already granted in a prior session. Authorization itself
  /// is requested later after the first booking so the prompt has context.
  func configureNotifications() {
    UNUserNotificationCenter.current().delegate = self
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let status = settings.authorizationStatus
      let authorized: Bool
      if #available(iOS 14.0, *) {
        authorized = status == .authorized || status == .provisional || status == .ephemeral
      } else {
        authorized = status == .authorized || status == .provisional
      }
      guard authorized else { return }
      DispatchQueue.main.async {
        UIApplication.shared.registerForRemoteNotifications()
      }
    }
  }

  func handleNotificationCall(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) {
    switch call.method {
    case "requestPermission":
      UNUserNotificationCenter.current().requestAuthorization(
        options: [.alert, .badge, .sound]
      ) { granted, _ in
        DispatchQueue.main.async {
          if granted {
            UIApplication.shared.registerForRemoteNotifications()
          }
          result(granted)
        }
      }

    case "getStatus":
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        DispatchQueue.main.async {
          result(Self.statusString(settings.authorizationStatus))
        }
      }

    case "openSettings":
      DispatchQueue.main.async {
        if let url = URL(string: UIApplication.openSettingsURLString),
           UIApplication.shared.canOpenURL(url) {
          UIApplication.shared.open(url)
        }
        result(nil)
      }

    case "showNotification":
      showLocalNotification(call.arguments, result: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func showLocalNotification(
    _ arguments: Any?,
    result: @escaping FlutterResult
  ) {
    guard let args = arguments as? [String: Any],
          let title = (args["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !title.isEmpty,
          let body = (args["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !body.isEmpty else {
      result(NativeModuleError(
        code: "NOTIFICATION_ERROR",
        message: "Notification title and body are required"
      ).flutterError)
      return
    }

    let bookingId = args["booking_id"] as? String ?? ""
    let type = args["type"] as? String ?? "status_changed"
    let deepLink = (args["deep_link"] as? String)
      ?? (bookingId.isEmpty ? "" : "serveeasy://bookings/\(bookingId)")
    let delayRaw = (args["delay_seconds"] as? NSNumber)?.doubleValue ?? 0
    let delaySeconds = max(0.2, delayRaw)

    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    var userInfo: [AnyHashable: Any] = ["type": type]
    if !bookingId.isEmpty {
      userInfo["booking_id"] = bookingId
    }
    if !deepLink.isEmpty {
      userInfo["deep_link"] = deepLink
    }
    content.userInfo = userInfo

    let trigger = UNTimeIntervalNotificationTrigger(
      timeInterval: delaySeconds,
      repeats: false
    )
    let suffix = bookingId.isEmpty ? UUID().uuidString : "\(bookingId).\(type).\(Int(Date().timeIntervalSince1970 * 1000))"
    let request = UNNotificationRequest(
      identifier: "serveeasy.\(suffix)",
      content: content,
      trigger: trigger
    )

    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let status = settings.authorizationStatus
      let authorized: Bool
      if #available(iOS 14.0, *) {
        authorized = status == .authorized || status == .provisional || status == .ephemeral
      } else {
        authorized = status == .authorized || status == .provisional
      }
      guard authorized else {
        DispatchQueue.main.async {
          result(NativeModuleError(
            code: "PERMISSION_DENIED",
            message: "Notifications are disabled. Enable them in Settings."
          ).flutterError)
        }
        return
      }
      UNUserNotificationCenter.current().add(request) { error in
        DispatchQueue.main.async {
          if let error {
            result(NativeModuleError(
              code: "NOTIFICATION_ERROR",
              message: error.localizedDescription
            ).flutterError)
          } else {
            result(nil)
          }
        }
      }
    }
  }

  // MARK: - Push

  func handleDeviceToken(_ deviceToken: Data) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    send("push_token", payload: ["token": token])
  }

  func handleRegistrationFailure(_ error: Error) {
    send("push_registration_failed", payload: [
      "message": error.localizedDescription,
    ])
  }

  // MARK: - Deep links

  func handle(url: URL) {
    var payload: [String: Any] = [
      "url": url.absoluteString,
      "kind": "booking",
    ]

    let components = url.pathComponents.filter { $0 != "/" }
    let bookingId: String?
    if url.host == "bookings" {
      bookingId = components.first
    } else if components.count >= 2 && components[0] == "bookings" {
      bookingId = components[1]
    } else {
      bookingId = nil
    }

    if let bookingId, !bookingId.isEmpty {
      payload["booking_id"] = bookingId
    }
    send("deep_link_opened", payload: payload)
  }

  // MARK: - Events

  private func send(_ type: String, payload: [String: Any]) {
    var event = payload
    event["native_event"] = type
    DispatchQueue.main.async { [weak self] in
      self?.enqueue(event)
    }
  }

  private func enqueue(_ event: [String: Any]) {
    if let sink = eventSink {
      sink(event)
    } else {
      // Cache events so a notification tapped before Dart subscribes is not lost.
      pendingEvents.append(event)
      if pendingEvents.count > 10 {
        pendingEvents.removeFirst()
      }
    }
  }

  private func sendNotification(
    _ content: UNNotificationContent,
    opened: Bool
  ) {
    var payload = Self.flatten(content.userInfo)
    if payload["title"] == nil && !content.title.isEmpty {
      payload["title"] = content.title
    }
    if payload["body"] == nil && !content.body.isEmpty {
      payload["body"] = content.body
    }
    send(
      opened ? "notification_opened" : "notification_received",
      payload: payload
    )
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

  private static func statusString(_ status: UNAuthorizationStatus) -> String {
    if #available(iOS 14.0, *) {
      switch status {
      case .authorized: return "authorized"
      case .denied: return "denied"
      case .notDetermined: return "notDetermined"
      case .provisional: return "provisional"
      case .ephemeral: return "ephemeral"
      @unknown default: return "unknown"
      }
    }

    switch status {
    case .authorized: return "authorized"
    case .denied: return "denied"
    case .notDetermined: return "notDetermined"
    case .provisional: return "provisional"
    @unknown default: return "unknown"
    }
  }

  // MARK: - FlutterStreamHandler

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    if !pendingEvents.isEmpty {
      let queued = pendingEvents
      pendingEvents.removeAll()
      queued.forEach { events($0) }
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
    sendNotification(notification.request.content, opened: false)
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .list, .sound, .badge])
    } else {
      completionHandler([.alert, .sound, .badge])
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let content = response.notification.request.content
    let userInfo = content.userInfo

    // An explicit deep_link wins; otherwise the booking_id in the payload is
    // enough for Dart to route to the booking detail.
    if let link = userInfo["deep_link"] as? String, let url = URL(string: link) {
      handle(url: url)
    } else {
      sendNotification(content, opened: true)
    }
    completionHandler()
  }
}
