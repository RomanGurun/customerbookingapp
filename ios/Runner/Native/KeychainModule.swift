import Foundation
import Flutter
import Security

/// JWT storage in the iOS Keychain. The Flutter side never receives a file path
/// or writes the token to Hive/SharedPreferences.
final class KeychainModule {
  private static func keychainError(_ action: String, status: OSStatus? = nil) -> NativeModuleError {
    let suffix = status.map { " (OSStatus: \($0))" } ?? ""
    return NativeModuleError(
      code: "KEYCHAIN_ERROR",
      message: "Could not \(action) the token in the Keychain\(suffix)"
    )
  }

  private let service = "com.serveeasy.jwt"
  private let account = "customer"

  private var baseQuery: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "saveToken":
      guard
        let arguments = call.arguments as? [String: Any],
        let token = arguments["token"] as? String,
        !token.isEmpty
      else {
        result(FlutterError(
          code: "KEYCHAIN_ERROR",
          message: "A non-empty token is required",
          details: nil
        ))
        return
      }
      do {
        try save(token)
        result(nil)
      } catch {
        result(error.asFlutterError)
      }

    case "readToken":
      do {
        result(try read())
      } catch {
        result(error.asFlutterError)
      }

    case "deleteToken":
      do {
        try delete()
        result(nil)
      } catch {
        result(error.asFlutterError)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func save(_ token: String) throws {
    guard let data = token.data(using: .utf8) else {
      throw Self.keychainError("encode")
    }
    // AfterFirstUnlock keeps the token available if the app is launched in
    // the background, but never syncs it to iCloud or another device.
    let attributes: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      kSecAttrSynchronizable as String: false,
    ]
    var query = baseQuery
    query.merge(attributes) { _, new in new }

    let addStatus = SecItemAdd(query as CFDictionary, nil)
    if addStatus == errSecDuplicateItem {
      let updateStatus = SecItemUpdate(
        baseQuery as CFDictionary,
        attributes as CFDictionary
      )
      guard updateStatus == errSecSuccess else {
        throw Self.keychainError("update", status: updateStatus)
      }
      return
    }
    guard addStatus == errSecSuccess else {
      throw Self.keychainError("save", status: addStatus)
    }
  }

  private func read() throws -> String? {
    var query = baseQuery
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne

    var item: AnyObject?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound {
      return nil
    }
    guard
      status == errSecSuccess,
      let data = item as? Data,
      let token = String(data: data, encoding: .utf8)
    else {
      throw Self.keychainError("read", status: status)
    }
    return token
  }

  private func delete() throws {
    let status = SecItemDelete(baseQuery as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw Self.keychainError("delete", status: status)
    }
  }
}
