# ServeEasy — Interviewer & Reviewer Guide

**ServeEasy** (`customer_booking`) is a cross-platform **Flutter 3.x (Material 3)** customer home-service booking application backed by **native Swift modules on iOS** and **native Kotlin modules + OpenStreetMap (`flutter_map`) on Android**. Services, provider coordinates, addresses, and pricing (`Rs.` / NPR) are localized to **Kathmandu Valley, Nepal**.

The project is designed to be evaluated **completely offline with zero backend setup** using an in-app `MockRepository` and `MockRealtimeClient`, while remaining ready to target a live REST + WebSocket API via a single `--dart-define=API_BASE_URL=...` flag.

> Related documentation: [`README.md`](README.md) · [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) · [`docs/DEMO.md`](docs/DEMO.md)

---

## 1. Quick Start for Reviewers

### Run in Mock Mode (Default, Zero Backend Setup)

```bash
flutter pub get

# iOS (macOS + Xcode)
cd ios && pod install && cd ..
flutter run --dart-define=API_BASE_URL=mock

# Android (emulator or physical device)
flutter run --dart-define=API_BASE_URL=mock
```

Optional release APK build for Android:

```bash
flutter build apk --release --dart-define=API_BASE_URL=mock
```

### Switch to a Real Backend

```bash
flutter run --dart-define=API_BASE_URL=https://api.example.com
```

`EnvConfig` ([`lib/core/config/env_config.dart`](lib/core/config/env_config.dart)) derives both the REST base URL and the WebSocket URL (`/ws/bookings`, upgrading `http` -> `ws`) from `API_BASE_URL`. UI and Cubit layers never branch on mock vs. real mode except for the single capability flag `Repository.supportsMockStatus`, which exposes the live-demo controls in mock mode.

### Demo Credentials & Built-In Edge-Case Triggers

On [`LoginPage`](lib/ui/auth/login_page.dart), tap **Fill** or enter:

- **Email**: `customer@serveeasy.test`
- **Password**: `Password123` *(any valid email with a password of at least 8 characters works in mock mode)*

Special mock inputs for verifying failure paths interactively:

| Trigger | Behaviour |
| --- | --- |
| Sign in with `expired@serveeasy.test` | Simulates HTTP `401` (`UnauthorizedFailure`) |
| Register with an email containing `exists` | Returns duplicate-account `ValidationFailure` |
| Search services for `boom` | Returns HTTP `500` (`ServerFailure`) |
| Book the `taken` slot (or an already-booked slot) | Returns HTTP `409` (`ConflictFailure`) without clearing user notes |
| Open `/services/missing` or `/bookings/missing` | Returns HTTP `404` (`NotFoundFailure`) |

---

## 2. End-to-End Customer Flow

1. **Splash & Session Restoration ([`SplashPage`](lib/ui/splash/splash_page.dart), [`SessionCubit`](lib/state/session/session_cubit.dart))**
   - Reads the JWT from native secure storage (`SecureTokenStore`: Swift Keychain on iOS, Android KeyStore AES-256-GCM on Android).
   - Restores non-sensitive `User` profile metadata from `HiveCache` if present and routes to `/home` or `/login`.
   - The JWT is **never** written to Hive or unencrypted preferences.

2. **Service Catalogue, Filters & Distance Sort ([`ServiceListPage`](lib/ui/services/service_list_page.dart), [`ServicesCubit`](lib/state/services/services_cubit.dart))**
   - Seeded catalog (`s1`–`s6`) features Kathmandu Valley services priced in NPR via [`AppCurrency.formatNpr`](lib/core/format/currency.dart):
     - `s1` Deep cleaning — `Rs. 2,500` (`Kathmandu Clean Co.`, Durbar Marg)
     - `s2` AC repair — `Rs. 3,200` (`PatanCool Technical`, Jhamsikhel, Lalitpur)
     - `s3` Hair styling — `Rs. 900` (`Thamel Style Studio`, Thamel)
     - `s4` Laptop setup — `Rs. 1,800` (`Putalisadak IT Hub`, Putalisadak)
     - `s5` Grocery delivery — `Rs. 350` (`Boudha Express Mart`, Boudha)
     - `s6` Math tutoring — `Rs. 1,200` (`Kumaripati Mentors`, Kumaripati, Lalitpur)
   - Debounced search (250 ms timer + sequence guard `_loadId`), category dropdown, NPR price bucket dropdown (`Any price`, `Under Rs. 1,000`, `Rs. 1,000–2,500`, `Over Rs. 2,500`), infinite-scroll pagination (`size = 20`), and **Nearest** distance sorting.

3. **Nearby Providers Map ([`NearbyPage`](lib/ui/services/nearby_page.dart), [`NativeMapView`](lib/ui/common/native_map_view.dart))**
   - Acquires a one-shot coordinate fix plus a live broadcast stream (`com.serveeasy/location_updates`), cancelling the stream and calling `stopUpdates` when disposed.
   - Regional proximity guard (`<= 100 km` to the nearest provider): if an emulator/simulator reports default coordinates outside Nepal (e.g., Cupertino or Mountain View), the map centers on Kathmandu Valley (`27.7172, 85.3240`) with provider pins instead of panning away; when GPS coordinates are in-region, distances in km and a user location indicator are shown.
   - **iOS** embeds a native `MKMapView` (`UiKitView`); **Android** renders an interactive OpenStreetMap `FlutterMap` with zoom/recenter buttons and pin selection cards (zero API-key friction for reviewers).

4. **Service Detail & Booking Creation ([`ServiceDetailPage`](lib/ui/services/service_detail_page.dart), [`BookingCreatePage`](lib/ui/bookings/booking_create_page.dart))**
   - Displays provider details, embedded single-pin map, a 3-day date selector, and available time slots.
   - Checkout includes a pre-filled, editable **Service address** (`Lazimpat, Ward 2, Kathmandu`, validated non-empty) and optional provider notes.
   - On submission, asks contextually for notification permission on the **first** booking (rather than on app launch), fires an automatic `"Booking submitted"` OS notification if authorized (or shows an in-app **Settings** snackbar if denied), and navigates directly to `/bookings/{id}`.

5. **Bookings, Live WebSocket Timeline & Automatic OS Notifications ([`BookingsPage`](lib/ui/bookings/bookings_page.dart), [`BookingDetailPage`](lib/ui/bookings/booking_detail_page.dart))**
   - Filter chips: `All`, `Upcoming` (`PENDING`, `CONFIRMED`, `IN_PROGRESS`), plus each status individually.
   - `BookingRules` ([`lib/domain/booking_rules.dart`](lib/domain/booking_rules.dart)) enforces legal status transitions and restricts cancellation to `PENDING` or `CONFIRMED` bookings.
   - In mock mode, eligible booking detail screens render **Live WebSocket demo (mock server)** controls:
     - **Simulate confirmed / in progress / completed update**: emits an event through `MockRealtimeClient` to advance the timeline in real time **and** dispatches an OS notification banner automatically.
     - **Test background push (5s)**: schedules a 5-second delayed local OS notification (`delay_seconds: 5`). Pressing Home lets reviewers see the system banner arrive and tap it to resume/open `#id` via `serveeasy://bookings/{id}`.

6. **Offline Mode & Responsive Layout**
   - `HiveCache` ([`lib/data/local/hive_cache.dart`](lib/data/local/hive_cache.dart)) mirrors service lists, booking lists, and user profile. On `NetworkFailure`, `ApiRepository` falls back to cached data and applies local filters/sorting cleanly.
   - `ConnectivityCubit` shows an `OfflineBanner`, disables mutations (slot picking, booking creation, cancellation, mock triggers), and automatically refreshes open screens and reconnects `WebSocketRealtimeClient` when connectivity returns.
   - `HomePage` switches from a bottom `NavigationBar` to a side `NavigationRail` at `>= 720dp`. `ResponsiveSplitView` switches from stacked navigation to a master/detail split layout at `>= 600dp` (300dp master width on 600–899dp tablets/portrait iPad, 380dp above).

---

## 3. Architecture & Codebase Map

ServeEasy follows a clean pragmatic layered architecture where the UI depends only on the abstract [`Repository`](lib/data/repository.dart) contract and immutable Cubit states:

```text
UI (lib/ui)                  Pages, design system widgets, ResponsiveSplitView, NativeMapView
   |
State (lib/state)            SessionCubit, ConnectivityCubit, ServicesCubit,
   |                         ServiceDetailCubit, BookingsCubit, BookingDetailCubit
Domain (lib/domain)          BookingRules (allowed transitions & cancellation eligibility)
   |
Data (lib/data)              Repository interface -> MockRepository / ApiRepository,
   |                         HiveCache, SecureTokenStore, RealtimeClient, native wrappers
Platform                     Dio + WebSocket (real) | in-app mock (default)
                             iOS Swift (Native/) | Android Kotlin (MainActivity.kt) + flutter_map
```

### Directory Layout

```text
lib/
  main.dart                              Bootstraps EnvConfig, HiveCache, native bridges, RepositoryFactory
  app.dart                               MultiRepositoryProvider/MultiBlocProvider, 401 listener, routes
  core/
    auth/unauthorized_bus.dart           Broadcast bus triggering logout on protected HTTP 401s
    config/env_config.dart               API_BASE_URL=mock vs real REST + WebSocket endpoint derivation
    connectivity/connectivity_service.dart  connectivity_plus wrapper (with unit-test fallback)
    errors/failure.dart                  Sealed Failure hierarchy mapped from HTTP & native error codes
    format/currency.dart                 AppCurrency.formatNpr -> "Rs. X,XXX"
    logger/app_logger.dart               In-memory ring-buffer logger redacting tokens, passwords, emails
    network/                             ApiClient (Dio error mapping), AuthInterceptor, ApiEndpoints
  domain/booking_rules.dart              State machine transitions & canCancel guard
  data/
    repository.dart                      Unified contract implemented by MockRepository & ApiRepository
    secure_token_store.dart              MethodChannel wrapper (com.serveeasy/keychain)
    local/hive_cache.dart                Hive mirror for services, bookings, user profile (excludes JWT)
    models/                              Equatable models + tolerant JSON parsing helpers
    realtime/                            BookingStatusEvent, MockRealtimeClient, WebSocketRealtimeClient
    remote/
      repository_factory.dart            Selects MockRepository or ApiRepository at startup
      mock/                              MockData (Kathmandu Valley) & MockRepository
      api_repository.dart                Dio REST calls with Hive offline fallback
    native/
      location_service.dart              Method/EventChannel wrapper (com.serveeasy/location*)
      notification_service.dart          Permission, status, Settings & showNotification wrapper
      native_events.dart                 Sealed AppNativeEvent stream parser (com.serveeasy/events)
  state/                                 Feature & app Cubits + Equatable states
  ui/
    auth/                                LoginPage, RegisterPage
    bookings/                            BookingsPage, BookingDetailPage, BookingCreatePage
    common/                              Theme, brand mark, reusable widgets, NativeEventCoordinator,
                                         ResponsiveSplitView, NativeMapView
    home/                                HomePage (NavigationBar < 720dp / NavigationRail >= 720dp)
    profile/                             ProfilePage (session info, Settings shortcut, sign out)
    services/                            ServiceListPage, ServiceDetailPage, NearbyPage
    splash/                              SplashPage

ios/Runner/
  AppDelegate.swift                      Registers NativeBridge, forwards APNs tokens/errors & serveeasy:// URLs
  Info.plist                             serveeasy URL scheme, location usage description, remote-notification mode
  Native/
    NativeBridge.swift                   Method/EventChannels, UNUserNotificationCenterDelegate, event queue
    KeychainModule.swift                 kSecClassGenericPassword storage (AfterFirstUnlockThisDeviceOnly)
    LocationModule.swift                 @MainActor async/await CLLocationManager + EventChannel stream
    MapPlatformView.swift                MKMapView UiKitView factory & pinTapped callback
    NativeErrors.swift                   Typed FlutterError helper
  RunnerTests/RunnerTests.swift          XCTest unit tests for Keychain, Location, errors & deep-link queue

android/app/src/main/
  AndroidManifest.xml                    INTERNET, FINE/COARSE_LOCATION, POST_NOTIFICATIONS, serveeasy://bookings filter
  kotlin/com/example/serve_easy/
    MainActivity.kt                      KeyStore AES-GCM, LocationManager, NotificationCompat + 5s scheduling,
                                         serveeasy:// Intent parsing & cold-start event queue

apns/                                    Simulated APNs payloads for iOS CI / xcrun simctl testing
test/                                    16 Dart unit & widget test suites
.github/workflows/ios-verify.yml         Format, analyze, Flutter test, XCTest & iPhone/iPad simulator capture
```

---

## 4. Native Bridges & Platform Parity

Both iOS and Android implement the same Dart-facing channel contracts (`lib/data/secure_token_store.dart`, `lib/data/native/*`, `lib/ui/common/native_map_view.dart`), surfacing uniform error codes (`KEYCHAIN_ERROR`, `PERMISSION_DENIED`, `LOCATION_UNAVAILABLE`, `NOTIFICATION_ERROR`, `PLATFORM_ERROR`) mapped via `Failure.fromCode`:

| Channel | Type | iOS Implementation (Swift) | Android Implementation (Kotlin / Dart) |
| --- | --- | --- | --- |
| `com.serveeasy/keychain` | `MethodChannel` | [`KeychainModule.swift`](ios/Runner/Native/KeychainModule.swift) (`SecItem*`, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, non-synchronizable) | [`MainActivity.kt`](android/app/src/main/kotlin/com/example/serve_easy/MainActivity.kt) (`AndroidKeyStore` 256-bit AES-GCM encrypting JWT + IV in private `SharedPreferences`) |
| `com.serveeasy/location` | `MethodChannel` | [`LocationModule.swift`](ios/Runner/Native/LocationModule.swift) (`CLLocationManager`, `@MainActor` continuation lists, 8 s timeout) | `LocationManager` (`getCurrentLocation` on API 30+ / `requestLocationUpdates` fallback, 2 min cached freshness check, 6 s timeout) |
| `com.serveeasy/location_updates` | `EventChannel` | Continuous `CLLocationManager` (`100 m` accuracy, `25 m` filter) | `GPS_PROVIDER` / `NETWORK_PROVIDER` (`5000 ms`, `25 m` filter) |
| `com.serveeasy/map` | Platform View / Map Widget | [`MapPlatformView.swift`](ios/Runner/Native/MapPlatformView.swift) (`MKMapView` `UiKitView` + `com.serveeasy/map_<id>`) | [`NativeMapView`](lib/ui/common/native_map_view.dart) (`flutter_map` + OpenStreetMap tiles, user marker, zoom/recenter controls, pin card) |
| `com.serveeasy/notifications` | `MethodChannel` | `UNUserNotificationCenter` (`requestPermission`, `getStatus`, `openSettings`, `showNotification`) | High-importance `NotificationChannel` (`serveeasy_booking_updates`), Android 13+ `POST_NOTIFICATIONS` + rationale check, `NotificationCompat` |
| `com.serveeasy/events` | `EventChannel` | [`NativeBridge.swift`](ios/Runner/Native/NativeBridge.swift) buffering up to 10 cold-start events until `onListen` | `pendingEvents` queue flushed on `onListen`, emitting `notification_received` and `deep_link_opened` from `onNewIntent` / launch `Intent` |

Non-mobile targets (`macOS`, desktop, web) and unit tests (`enablePlatform: false`) degrade safely to in-memory fallbacks without breaking app or test execution.

---

## 5. Key Engineering Highlights to Inspect

- **Navigation & Cold-Start Deep Links ([`NativeEventCoordinator`](lib/ui/common/native_event_coordinator.dart))**: Wraps `MaterialApp` above routes, listens to `com.serveeasy/events`, buffers deep links when `SessionStatus.unknown` (cold start) until auth resolves, prompts `/login` if signed out then resumes the target `/bookings/{id}`, and skips duplicate pushes if the user is already on that booking route.
- **Resilient Realtime Updates ([`WebSocketRealtimeClient`](lib/data/realtime/realtime_client.dart))**: Awaits `channel.ready` before resetting backoff attempts (`500 ms * 2^attempt` capped at `2^5 = 16 s` + `0–25%` jitter), resets and reconnects immediately when `ConnectivityService` signals reconnection, and deduplicates consecutive identical timeline entries inside `BookingsCubit` / `BookingDetailCubit`.
- **Protected Auth Lifecycle ([`AuthInterceptor`](lib/core/network/auth_interceptor.dart), [`UnauthorizedBus`](lib/core/auth/unauthorized_bus.dart))**: Attaches `Authorization: Bearer <token>` on protected requests, omits it on `/auth/login` and `/auth/register`, and fires `UnauthorizedBus` on non-auth `401` responses so `SessionCubit` clears the token/cache and returns to `/login`.
- **Swift Concurrency & Leak Prevention ([`LocationModule.swift`](ios/Runner/Native/LocationModule.swift), [`MapPlatformView.swift`](ios/Runner/Native/MapPlatformView.swift))**: Uses continuation arrays so back-to-back `current()` + `watch()` calls share one `CLLocationManager` prompt cleanly without leaking checked continuations, checks `hasListener` after authorization, and clears channel handlers in `deinit`.

---

## 6. Testing & CI Verification

### Automated Checks

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test

# Native iOS XCTests (macOS with Xcode + CocoaPods)
cd ios && xcodebuild test \
  -workspace Runner.xcworkspace \
  -scheme Runner \
  -destination "platform=iOS Simulator,name=iPhone 16 Pro" \
  -only-testing:RunnerTests \
  CODE_SIGNING_ALLOWED=NO
```

- **Dart & Flutter suite (16 files in `test/`)**: covers domain rules (`booking_rules_test.dart`), tolerant JSON parsing (`model_parsing_test.dart`), `AuthInterceptor` (`auth_interceptor_test.dart`), `MockRepository` filtering/errors/custom addresses (`mock_repository_test.dart`), `BookingsCubit` live merges (`bookings_cubit_test.dart`), `LocationService` & `NotificationService` channel contracts (`location_service_test.dart`, `notification_service_test.dart`), `AppNativeEvent` parsing (`native_event_test.dart`), split vs. phone responsive layouts (`responsive_layout_test.dart`, `service_list_navigation_test.dart`, `booking_list_states_test.dart`), offline blocking + 409 conflict + auto-notifications (`booking_create_offline_test.dart`), mock live status + denied settings prompt (`booking_detail_live_test.dart`), 401/cold-start deep-link routing (`app_navigation_test.dart`), map widget (`native_map_view_test.dart`), and login form validation (`widget_test.dart`).
- **Native XCTest (`ios/RunnerTests/RunnerTests.swift`)**: tests Keychain save/read/delete round trips, empty-token `KEYCHAIN_ERROR`, `NativeModuleError` mapping, `LocationModule` status/`stopUpdates`, cold-start `serveeasy://bookings/b2` event queueing, and `showNotification` input validation.
- **GitHub Actions CI ([`.github/workflows/ios-verify.yml`](.github/workflows/ios-verify.yml))**: pins Flutter `3.41.9`, runs formatting/analyze/test/XCTest, builds simulator binaries, triggers `apns/booking_confirmed.apns`, `apns/status_changed.apns`, and `serveeasy://bookings/b2` across both `iPhone` and `iPad` matrix runners, and uploads `ios-evidence-iPhone` and `ios-evidence-iPad` screenshot + video artifacts.

---

## 7. Trade-offs & Production Readiness Notes

- **In-app Mock vs. Local HTTP Mock Server**: Keeps `flutter run` and widget tests completely self-contained with zero external processes, at the cost that `MockRepository` does not hit Dio's HTTP pipeline in mock mode (Dio + `AuthInterceptor` are verified separately in `auth_interceptor_test.dart` and `ApiRepository`).
- **Local Notifications vs. Server Push Server**: `AppDelegate.swift` and `NativeBridge.swift` already wire APNs token forwarding (`push_token` -> `/devices`) and remote payload parsing, while local `showNotification` scheduling makes the live status & background deep-link demo self-contained on both iOS and Android without requiring an external APNs key or Firebase project setup.
- **Android Map Choice (`flutter_map`)**: Chosen instead of the Google Maps Android SDK so any reviewer can build and test interactive Android maps immediately without supplying a billing-enabled Google Maps API key.
- **Release Signing & Verified App Links**: [`android/app/build.gradle.kts`](android/app/build.gradle.kts) currently uses the debug signing config for release builds (`flutter build apk --release`), and deep links use the custom scheme `serveeasy://`. Production release would add release keystore/Provisioning credentials plus hosted HTTPS Universal Links / Android App Links alongside `serveeasy://`.

