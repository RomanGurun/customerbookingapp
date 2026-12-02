import Flutter
import UIKit
import XCTest

@testable import Runner

final class RunnerTests: XCTestCase {
  private let keychain = KeychainModule()

  override func setUp() {
    super.setUp()
    _ = call("deleteToken")
  }

  override func tearDown() {
    _ = call("deleteToken")
    super.tearDown()
  }

  func testKeychainRoundTrip() {
    XCTAssertNil(call("saveToken", ["token": "token-123"]))
    XCTAssertEqual(call("readToken") as? String, "token-123")

    XCTAssertNil(call("deleteToken"))
    XCTAssertNil(call("readToken") as? String)
  }

  func testEmptyTokenReturnsTypedError() {
    let result = call("saveToken", ["token": ""])
    let error = result as? FlutterError

    XCTAssertEqual(error?.code, "KEYCHAIN_ERROR")
  }

  func testNativeErrorMapsToFlutterError() {
    let error = NativeModuleError(
      code: "PERMISSION_DENIED",
      message: "Location access is disabled"
    )

    XCTAssertEqual(error.flutterError.code, "PERMISSION_DENIED")
    XCTAssertEqual(error.flutterError.message, "Location access is disabled")
  }

  private func call(_ method: String, _ arguments: Any? = nil) -> Any? {
    let completed = expectation(description: method)
    var output: Any?

    keychain.handle(
      FlutterMethodCall(methodName: method, arguments: arguments)
    ) { result in
      output = result
      completed.fulfill()
    }

    wait(for: [completed], timeout: 2)
    return output
  }
}
