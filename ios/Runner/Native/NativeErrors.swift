import Foundation
import Flutter

/// Stable error codes that Dart maps back to typed `Failure` objects.
struct NativeModuleError: LocalizedError, CustomStringConvertible {
  let code: String
  let message: String

  var errorDescription: String? { message }
  var description: String { message }

  var flutterError: FlutterError {
    FlutterError(code: code, message: message, details: nil)
  }
}

extension Error {
  var asFlutterError: FlutterError {
    (self as? NativeModuleError)?.flutterError ??
        FlutterError(code: "PLATFORM_ERROR", message: localizedDescription, details: nil)
  }
}
