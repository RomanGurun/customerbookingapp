# ServeEasy — Project Walkthrough & Technical Discussion Notes

A concise reference for walking the hiring team through the codebase, demoing key flows, and answering follow-up engineering questions.

---

## 1. 30-Second Project Summary

> **ServeEasy** is an iPhone and iPad customer service-booking app built with **Flutter 3 + Cubit** on the UI/state side and **native Swift modules** for iOS-specific capabilities: **Keychain** JWT storage, **Core Location** fixes and streams, an embedded **MapKit** `UiKitView`, **APNs** push handling, and `serveeasy://` deep links. It runs offline out of the box against an in-app `MockRepository` + `MockRealtimeClient`, and switches to `ApiRepository` (`Dio` + `AuthInterceptor` + `WebSocketRealtimeClient`) via `--dart-define=API_BASE_URL=...`.

---

## 2. Codebase Map (Where Everything Lives)

```text
lib/
  main.dart                              Bootstraps EnvConfig, HiveCache, SecureTokenStore, native wrappers, RepositoryFactory
  app.dart                               Root MultiRepositoryProvider/MultiBlocProvider, 401 logout listener, route generator
  core/
    config/env_config.dart               API_BASE_URL switch ('mock' vs real REST + WS URL)
    network/api_client.dart              Dio wrapper mapping HTTP 400/401/403/404/409/500 & network errors -> typed Failure
    network/auth_interceptor.dart        Attaches Bearer JWT from Keychain; fires UnauthorizedBus on protected 401s
    errors/failure.dart                  Sealed Failure hierarchy mapped from HTTP codes and Swift error codes
    connectivity/connectivity_service.dart  Online/offline stream (with test-safe MissingPluginException handling)
    logger/app_logger.dart               Ring-buffer logger that redacts Bearer tokens, passwords, and emails
  domain/
    booking_rules.dart                   Allowed booking transitions & cancellation rules (PENDING/CONFIRMED only)
  data/
    repository.dart                      Abstract contract shared by mock and real implementations
    secure_token_store.dart              Typed Dart wrapper over com.serveeasy/keychain MethodChannel
    local/hive_cache.dart                Hive mirror for services, bookings, and user profile (never JWT)
    realtime/realtime_client.dart        MockRealtimeClient & WebSocketRealtimeClient (backoff + jitter + reconnect)
    remote/repository_factory.dart       Selects MockRepository or ApiRepository at startup
    remote/api_repository.dart           Dio REST repository with Hive offline read fallbacks
    remote/mock/mock_repository.dart     In-memory fake API with simulated latency, errors (400/401/404/409/500), and WS emit
    native/location_service.dart         Typed wrapper over com.serveeasy/location & com.serveeasy/location_updates
    native/notification_service.dart     Wrapper over com.serveeasy/notifications (permission, status, Settings)
    native/native_events.dart            Typed AppNativeEvent parser over com.serveeasy/events
  state/                                 SessionCubit, ConnectivityCubit, ServicesCubit, ServiceDetailCubit, BookingsCubit, BookingDetailCubit
  ui/                                    10 screens + AppBrand, AppTheme, shared DesignWidgets, StateWidgets, ResponsiveSplitView, NativeMapView
ios/Runner/
  AppDelegate.swift                      Registers NativeBridge, forwards APNs tokens/errors and deep-link URLs
  Info.plist                             serveeasy:// URL scheme, NSLocationWhenInUseUsageDescription, remote-notification background mode
  Native/
    NativeBridge.swift                   Owns all MethodChannels, EventChannels, UNUserNotificationCenterDelegate, cold-start event queue
    KeychainModule.swift                 kSecClassGenericPassword JWT persistence
    LocationModule.swift                 async/await Core Location one-shot fixes & EventChannel stream
    MapPlatformView.swift                MKMapView UiKitView with multi-pin annotations & pinTapped callback
    NativeErrors.swift                   Typed FlutterError codes (KEYCHAIN_ERROR, PERMISSION_DENIED, LOCATION_UNAVAILABLE)
  RunnerTests/RunnerTests.swift          XCTest coverage for Keychain, Location status/stop, NativeModuleError, and deep-link queueing
```

---

## 3. Architecture Decisions (Why It Is Built This Way)

### Why pragmatic layered architecture (instead of heavy Clean Architecture boilerplate)?
- **Separation of concerns without over-engineering**: The presentation layer (`lib/ui`) never touches `Dio`, `Hive`, or platform channels. Business rules (`BookingRules`) live in `lib/domain`, state transitions live in `lib/state`, and data implementations sit behind `Repository`.
- **Why no single-method `UseCase` classes**: For a 10-screen app built in a 6–8 hour window, wrapping every repository call in a separate `UseCase` class adds boilerplate without improving testability. If features grow (for example multi-step checkout combining payment + booking + calendar sync), extracting shared use cases fits cleanly between `state/` and `data/`.

### Why custom JWT + Swift Keychain instead of Firebase Auth?
- The assessment requires `POST /auth/login` returning `{ access_token, expires_in, user }`, sending `Authorization: Bearer <token>` through an interceptor, handling HTTP `401` auto-logout, and storing the JWT in the native iOS Keychain via Swift (`kSecClassGenericPassword`).
- Firebase Auth manages tokens inside its own SDK and would bypass both the REST auth contract and the native Swift Keychain module.

---

## 4. Follow-Up Discussion Q&A (Section 11 Prep)

### Q1. Why did you choose Cubit, and how would it scale to 30+ screens?
- **Why Cubit**: Screens here map directly to user intents (`load`, `setPriceRange`, `selectDate`, `cancel`) emitting immutable `Equatable` states. Cubit avoids separate Event classes while keeping unidirectional flow and easy unit testing (`BookingsCubit.withState` + stream injection).
- **Why over Provider / Riverpod / full Bloc**:
  - Compared to `ChangeNotifier`/Provider, immutable states prevent accidental partial mutations and make loading/error/offline transitions explicit.
  - Compared to full `Bloc`, we don't need event transformers like `debounceTime`/`switchMap` everywhere (`ServicesCubit.setQuery` handles search debounce with a cancellable `Timer` + `_loadId` sequence guard).
- **Scaling to 30+ screens**:
  - Only global cross-cutting state (`SessionCubit`, `ConnectivityCubit`) lives above `MaterialApp`.
  - Feature Cubits (`ServicesCubit`, `BookingsCubit`, detail Cubits) are scoped to their route subtree so they dispose automatically when popped.
  - At 30+ screens, split `lib/` into feature packages (`features/auth`, `features/catalog`, `features/bookings`, `core/`) sharing `Repository`, `Failure`, and the design system.

### Q2. How do platform channels and `MapPlatformView` handle errors, threading, and `@MainActor` in Swift?
- **Typed errors**: `NativeModuleError` converts module failures into `FlutterError` with stable codes (`KEYCHAIN_ERROR`, `PERMISSION_DENIED`, `LOCATION_UNAVAILABLE`, `PLATFORM_ERROR`). Dart converts them via `Failure.fromCode` rather than string-matching raw exceptions.
- **Threading & `@MainActor`**:
  - `LocationModule` runs async channel handlers inside `Task { @MainActor in ... }` using `withCheckedContinuation` / `withCheckedThrowingContinuation` and an 8-second timeout `DispatchWorkItem`.
  - Multiple concurrent calls to `ensureAuthorization()` or `currentCoordinate()` append to `authorizationContinuations` / `locationContinuations` arrays instead of overwriting a single continuation (avoiding leaked Swift continuations when `NearbyPage` starts `watch()` and `current()` back-to-back). It also ignores initial `.notDetermined` callbacks until the user acts on the prompt.
  - `NativeBridge.send(...)` dispatches `EventSink` emissions to `DispatchQueue.main.async` and buffers up to 10 cold-start events in `pendingEvents` until `onListen` attaches.
- **MapKit (`UiKitView`)**:
  - `MapViewFactory` creates `MapPlatformView` (`MKMapView` inside a constrained `UIView`) registered as `com.serveeasy/map`.
  - Dart sends pin updates on a per-view channel (`com.serveeasy/map_<viewId>` -> `updatePins`), and Swift calls `pinTapped` on `mapView(_:didSelect:)`. `deinit` clears `channel.setMethodCallHandler(nil)` to avoid retain cycles.

### Q3. Keychain accessibility options & what happens after app reinstall?
- **Settings used in `KeychainModule.swift`**:
  - `kSecClassGenericPassword` with `kSecAttrService: "com.serveeasy.jwt"` and `kSecAttrAccount: "customer"`.
  - `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` — readable after the user's first unlock since boot (even if iOS wakes the app in the background for push/silent updates), and never migrated to another device.
  - `kSecAttrSynchronizable: false` — never synced via iCloud Keychain.
- **App reinstall nuance**:
  - On iOS, Keychain entries live outside the app's sandbox (`securityd`), so **Keychain items survive app uninstall and reinstall** on the same device!
  - If a fresh install needs to force sign-in, either store a small non-sensitive `hasLaunched` flag in Hive/`UserDefaults` (which *is* wiped on uninstall) and call `deleteToken()` on first launch, or rely on backend token expiration (`401` -> `UnauthorizedBus` clears the stale Keychain item).

### Q4. Background location on iOS: permission levels, significant-change monitoring, and battery cost
- **Current implementation (battery-first)**:
  - Uses `requestWhenInUseAuthorization()`, `kCLLocationAccuracyHundredMeters`, and `distanceFilter = 25` meters.
  - `NearbyPage.dispose()` cancels the `EventChannel` subscription (triggering Swift `onCancel` -> `stopUpdatingLocation()`) and also invokes `stopUpdates`, and `LocationModule` checks `hasListener` after awaiting authorization so closing the screen before answering the prompt never starts GPS updates.
- **If background tracking were required**:
  - Requires `Always` authorization (`NSLocationAlwaysAndWhenInUseUsageDescription`) plus `UIBackgroundModes: location`.
  - Prefer `startMonitoringSignificantLocationChanges()` (cell/Wi-Fi tower shifts ~500m+, wakes terminated apps at minimal power) or `CLCircularRegion` geofencing over continuous high-accuracy GPS (`kCLLocationAccuracyBest`), which rapidly drains battery.
  - **App Store review**: Apple strictly scrutinizes `Always` permission and rejects apps that request background location without a visible, continuous user benefit (plus iOS 17+ requires `PrivacyInfo.xcprivacy` declarations where applicable).

### Q5. APNs vs FCM, Notification Service Extensions, and Universal Links vs Custom URL Schemes
- **APNs vs FCM**:
  - **APNs directly** (used here) avoids heavy Firebase SDK dependencies and gives native control over tokens, `UNUserNotificationCenterDelegate`, and simulator `.apns` testing.
  - **Choose FCM** when targeting Android + iOS through one server push pipeline, using topic subscriptions, or needing delivery telemetry across platforms.
- **Notification Service Extensions (`UNNotificationServiceExtension`)**:
  - Triggered by iOS before displaying a banner when `"mutable-content": 1` is set in the `aps` dictionary (our `apns/*.apns` payloads already include it). Used to download image/rich attachments or decrypt end-to-end encrypted notification text in a separate extension target.
- **Custom URL Scheme (`serveeasy://`) vs Universal Links (`https://`)**:
  - `serveeasy://bookings/{id}` (`CFBundleURLTypes` in `Info.plist`) is quick to test via `xcrun simctl openurl` and Safari with no web server needed.
  - **Universal Links** require an `Associated Domains` entitlement and hosting `apple-app-site-association` over HTTPS, but cannot be claimed by another app and gracefully fall back to the website if the app is not installed.

### Q6. Finding memory leaks & battery drain with Instruments; Flutter rebuilds & list performance
- **Xcode Instruments**:
  - **Leaks & Allocations**: Check retain cycles across `FlutterMethodChannel` handlers (`[weak self]` closures, `MapPlatformView.deinit` clearing its handler) and ensure `LocationModule` continuations always resume once.
  - **Energy Log / Location instrument**: Verify `CLLocationManager` stops immediately when `NearbyPage` closes.
- **Flutter performance**:
  - Lazy rendering with `ListView.separated` / `ListView.builder` (only visible cards built).
  - Scoped `BlocProvider` / `BlocBuilder` per screen/pane rather than rebuilding the whole app tree; `ValueKey(_selectedId)` prevents stale split-view state reuse while cleanly disposing the previous detail Cubit.
  - All `TextEditingController`, `Timer`, and `StreamSubscription` instances are disposed/cancelled in `dispose()` / `close()`.
  - DevTools **Performance** / **Rebuild Counts** verify minimal rebuild scope during scroll and WebSocket updates.

### Q7. Handling 409 slot conflicts and WebSocket reconnection
- **409 Conflict**:
  - `MockRepository.createBooking` (and `ApiClient.mapDioError` for HTTP `409`) throws `ConflictFailure`. `BookingCreatePage` catches `Failure`, re-enables the button, keeps the user's notes intact, and shows the server message (`"This slot was just taken"`). On a real server, uniqueness constraints or database transactions guarantee only one user wins the slot.
- **WebSocket reconnection**:
  - `WebSocketRealtimeClient` awaits `channel.ready` before resetting `_attempt = 0` (so failed handshakes do not reset backoff), schedules a single reconnect `Timer` with exponential backoff (`500ms * 2^attempt`, capped at `2^5 = 16s`) + random jitter (`0–25%`), and reconnects immediately when `ConnectivityService` reports connectivity restored.
  - `BookingsCubit` and `BookingDetailCubit` merge incoming `BookingStatusEvent`s by `bookingId` without duplicating consecutive identical timeline entries.

### Q8. App Store release path
- **Certificates & Profiles**: Apple Distribution Certificate + App ID with Push Notifications capability + App Store / Ad Hoc Provisioning Profile (managed via Xcode Automatic Signing or Fastlane `match`).
- **Build & TestFlight**: Archive release build (`flutter build ipa`), upload to App Store Connect, distribute via TestFlight (internal testers immediately; external testers after Beta App Review).
- **App Store Review essentials**: Accurate `NSLocationWhenInUseUsageDescription` string, `PrivacyInfo.xcprivacy` manifest if required APIs/SDKs apply, `ITSAppUsesNonExemptEncryption` declaration, demo reviewer credentials, and account deletion flow if registration is offered in-app.

---

## 5. Live-Coding Cheat Sheet (If Asked to Add a Feature Live)

- **Adding a new service filter** (e.g. minimum rating):
  1. Add parameter to [Repository.getServices](../lib/data/repository.dart), `MockRepository`, and `ApiRepository` (including offline fallback).
  2. Add field + `copyWith` flag to [ServicesState](../lib/state/services/services_state.dart) and setter method to [ServicesCubit](../lib/state/services/services_cubit.dart).
  3. Add a `FilterChip` or `FilterPillDropdown` to the filter `Wrap` in [ServiceListPage](../lib/ui/services/service_list_page.dart).
- **Adding a new Swift MethodChannel call**:
  1. Add a `case "<method>":` inside `handle(_:result:)` in the Swift module (or `NativeBridge.swift`) returning a value or `FlutterError(code: ..., message: ..., details: nil)`.
  2. Add a typed method in the corresponding Dart wrapper (`lib/data/native/` or `SecureTokenStore`) catching `PlatformException` and mapping via `Failure.fromCode`.

---

## 6. Quick Pre-Submission Verification Commands

```bash
# Dart checks
dart format --set-exit-if-changed .
flutter analyze
flutter test

# iOS setup & native XCTest (on macOS with Xcode)
flutter pub get
cd ios && pod install && cd ..
cd ios && xcodebuild test \
  -workspace Runner.xcworkspace \
  -scheme Runner \
  -destination "platform=iOS Simulator,name=iPhone 16 Pro" \
  -only-testing:RunnerTests \
  CODE_SIGNING_ALLOWED=NO

# Simulator push & deep link verification (app signed in & backgrounded)
xcrun simctl push booted com.example.serveEasy apns/booking_confirmed.apns
xcrun simctl push booted com.example.serveEasy apns/status_changed.apns
xcrun simctl openurl booted "serveeasy://bookings/b2"
```
