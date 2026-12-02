import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let registrar = registrar(forPlugin: "NativeBridge") {
      NativeBridge.shared.register(
        messenger: registrar.messenger(),
        registrar: registrar
      )
    }

    // Only install the notification delegate here. Authorization is requested
    // later, after the first booking, so the prompt has context.
    NativeBridge.shared.configureNotifications()

    if let url = launchOptions?[.url] as? URL {
      NativeBridge.shared.handle(url: url)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    NativeBridge.shared.handle(url: url)
    return super.application(app, open: url, options: options)
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    NativeBridge.shared.handleDeviceToken(deviceToken)
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    NativeBridge.shared.handleRegistrationFailure(error)
  }
}
