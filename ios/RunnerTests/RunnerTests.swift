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
    let saveResult = call("saveToken", ["token": "token-123"])
    if let error = saveResult as? FlutterError {
      XCTFail("saveToken returned \(error.code): \(error.message ?? "")")
    }
    XCTAssertNil(saveResult)
    XCTAssertEqual(call("readToken") as? String, "token-123")

    let deleteResult = call("deleteToken")
    if let error = deleteResult as? FlutterError {
      XCTFail("deleteToken returned \(error.code): \(error.message ?? "")")
    }
    XCTAssertNil(deleteResult)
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

  func testLocationStatusAndStopUpdates() {
    let location = LocationModule()
    let statusExpectation = expectation(description: "authorizationStatus")
    var statusValue: String?

    location.handle(
      FlutterMethodCall(methodName: "authorizationStatus", arguments: nil)
    ) { result in
      statusValue = result as? String
      statusExpectation.fulfill()
    }
    wait(for: [statusExpectation], timeout: 2)
    XCTAssertNotNil(statusValue)

    let stopExpectation = expectation(description: "stopUpdates")
    var stopResult: Any?
    location.handle(
      FlutterMethodCall(methodName: "stopUpdates", arguments: nil)
    ) { result in
      stopResult = result
      stopExpectation.fulfill()
    }
    wait(for: [stopExpectation], timeout: 2)
    XCTAssertNil(stopResult)
  }

  func testDeepLinkQueuesUntilListenerAttaches() {
    let bridge = NativeBridge()
    let received = expectation(description: "deepLink")
    var captured: [String: Any]?

    bridge.handle(url: URL(string: "serveeasy://bookings/b2")!)

    let listenWait = expectation(description: "drainMainQueue")
    DispatchQueue.main.async {
      _ = bridge.onListen(withArguments: nil) { event in
        captured = event as? [String: Any]
        received.fulfill()
      }
      listenWait.fulfill()
    }

    wait(for: [listenWait, received], timeout: 2)
    _ = bridge.onCancel(withArguments: nil)

    XCTAssertEqual(captured?["native_event"] as? String, "deep_link_opened")
    XCTAssertEqual(captured?["booking_id"] as? String, "b2")
  }

  func testShowNotificationRequiresTitleAndBody() {
    let bridge = NativeBridge()
    let completed = expectation(description: "showNotification")
    var output: Any?

    let call = FlutterMethodCall(
      methodName: "showNotification",
      arguments: ["title": "", "body": ""]
    )
    bridge.handleNotificationCall(call) { result in
      output = result
      completed.fulfill()
    }

    wait(for: [completed], timeout: 2)
    let error = output as? FlutterError
    XCTAssertEqual(error?.code, "NOTIFICATION_ERROR")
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
