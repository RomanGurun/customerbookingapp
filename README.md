# ServeEasy

ServeEasy is a customer booking app for home services localized to **Kathmandu Valley, Nepal** (`Rs.` / NPR pricing). Customers can browse and filter providers, check availability, confirm bookings with a service address, follow a booking's status in real time with automatic OS notifications, and keep working when the network drops. The Flutter UI is backed by native **Swift** modules on iOS (Keychain, Core Location, MapKit, `UNUserNotificationCenter`/APNs) and native **Kotlin** bridges plus interactive OpenStreetMap (`flutter_map`) on Android.

The app runs without a backend. A built-in mock repository and mock WebSocket cover the full journey so the project can be reviewed offline.

> **For interviewers & reviewers:** Start with [`INTERVIEWER_GUIDE.md`](INTERVIEWER_GUIDE.md) for a structured walkthrough of the customer flow, architecture, iOS/Android native bridges, notification/deep-link setup, test suite, and trade-offs.

## Features

- Sign in and registration with validation and a persisted session.
- Service catalogue with search, category/price filters, pagination, and
  distance sorting.
- Service detail with provider map, available dates and slots, and booking
  confirmation.
- Booking list (`Upcoming`, `Completed`, `Cancelled`, plus individual status filters)
  and detail with a status timeline, cancellation, and live status updates over
  WebSocket.
- Offline mode: cached services and bookings stay readable, cached detail pages
  open, booking actions are disabled until connectivity returns, and screens
  refresh automatically when back online.
- Push notifications and deep links routed into the matching booking.
- Responsive layout: a master/detail split view on iPad and regular-width
  screens, with navigation stacks on phones.
- Light and dark themes, large-text friendly controls, and semantic labels on
  key actions.

## Stack

| Layer | Choice |
| --- | --- |
| UI | Flutter 3.x, Material 3 |
| State | `flutter_bloc` / Cubit |
| HTTP | Dio with an auth interceptor |
| Realtime | `web_socket_channel` with reconnect backoff |
| Cache | Hive |
| Maps | MapKit `UiKitView` (iOS) / `flutter_map` + OpenStreetMap (Android) |
| Native | Swift (Keychain, Core Location, MapKit, UserNotifications/APNs) & Kotlin (AndroidKeyStore, LocationManager, NotificationCompat, Intent deep links) |

## Requirements

- Flutter 3.41.9 (stable) with Dart 3. The CI workflow pins this version.
- **iOS**: macOS, Xcode 16+, CocoaPods, and an iOS 13+ simulator runtime.
- **Android**: Android SDK / emulator or physical device. Desktop and web targets run with in-memory fallbacks for the native modules.

## Run it

```bash
flutter pub get
cd ios && pod install && cd ..

# Mock mode is the default.
flutter run --dart-define=API_BASE_URL=mock
```

Choose an iPhone simulator for the single-column flow or an iPad simulator for
the split layout:

```bash
flutter run -d "iPhone 16 Pro" --dart-define=API_BASE_URL=mock
flutter run -d "iPad Pro 13-inch (M4)" --dart-define=API_BASE_URL=mock
```

### Mock credentials

Any valid email and a password of at least 8 characters works:

```text
customer@serveeasy.test
Password123
```

Useful mock shortcuts:

| Input | Result |
| --- | --- |
| `expired@serveeasy.test` | Login returns `401`, exercising the unauthorized flow |
| An email containing `exists` | Registration reports an existing account |
| Search query `boom` | Service list returns a server error |
| Service id `missing` | Service detail returns not found |

Seeded services are `s1`–`s6`; seeded bookings are `b1`–`b5`. The `taken` slot
returns a `409` conflict.

### Switching to a real backend

```bash
flutter run \
  --dart-define=API_BASE_URL=https://api.example.com
```

The REST base URL and the WebSocket URL (`/ws/bookings`) are derived from the
same value. Headers, endpoints, and the expected payloads are defined in
`lib/core/network`, `lib/data/remote/api_repository.dart`, and
`lib/data/models`.

## Native modules (iOS & Android)

| Channel | Type | Purpose |
| --- | --- | --- |
| `com.serveeasy/keychain` | MethodChannel | Save, read, and delete the JWT (Swift Keychain on iOS; KeyStore AES-GCM on Android). The token never enters Hive. |
| `com.serveeasy/location` | MethodChannel | One-shot location fix for distance sorting. |
| `com.serveeasy/location_updates` | EventChannel | Continuous fixes while the nearby map is visible. |
| `com.serveeasy/map` | `UiKitView` / `FlutterMap` | Multi-pin MapKit view on iOS; interactive OSM `flutter_map` on Android. |
| `com.serveeasy/notifications` | MethodChannel | Permission request, status, local OS alerts (`showNotification`), and Settings shortcut. |
| `com.serveeasy/events` | EventChannel | Push token, push received/opened, and `serveeasy://` deep-link events. |

Deep links are also delivered from a cold start. Events that arrive before Flutter subscribes are queued on the native side and flushed when the event channel opens.

Notification permission is requested after the first successful booking, so the prompt appears with context instead of at launch. On booking creation or in-app mock WebSocket updates, `showNotification` fires real OS banners automatically on both iOS and Android without requiring Terminal push commands.

### Push and deep-link checks (iOS Simulator CLI)

With the app installed on a booted simulator:

```bash
# Confirmation push
xcrun simctl push booted com.example.serveEasy apns/booking_confirmed.apns

# Status-change push
xcrun simctl push booted com.example.serveEasy apns/status_changed.apns

# Deep link into a booking
xcrun simctl openurl booted "serveeasy://bookings/b2"
```

Tap the notification while the app is foregrounded or backgrounded to exercise
the `notification_opened` path. The bundle id is `com.example.serveEasy` and
the URL scheme is `serveeasy`.

## Architecture

```text
lib/
  core/        config, Dio client, interceptors, connectivity, NPR currency, errors, logging
  data/        models, repository contract, mock/real repositories, Hive cache,
               secure token store, realtime client, native channel wrappers
  domain/      booking status transition rules
  state/       session, services, bookings, detail, and connectivity cubits
  ui/          auth, home, services, bookings, profile, shared widgets
ios/Runner/
  Native/      KeychainModule, LocationModule, MapPlatformView, NativeBridge
  RunnerTests/ XCTest coverage for Keychain, Location, notifications, and deep links
android/app/
  src/main/    MainActivity.kt (KeyStore AES-GCM, LocationManager, NotificationCompat, deep links)
```

The UI talks to the `Repository` interface only. `RepositoryFactory` picks
`MockRepository` or `ApiRepository` from `API_BASE_URL`; both expose the same
methods and realtime stream. Cubits own loading/error/empty states, and shared
widgets render those states consistently.

Offline behaviour is layered: Hive holds the last service and booking lists,
`ApiRepository` falls back to cached data on network failures, and the
connectivity cubit drives the banners and disabled actions. The JWT is the
exception to local caching and lives only in the iOS Keychain / Android KeyStore.

More detail: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Tests and checks

```bash
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

The Dart suite covers models, booking rules, the auth interceptor, the mock
repository, cubits, native event parsing, location fallback, offline booking,
booking confirmation, responsive split layout switching, 401/deep-link routing,
and live-status updates.

Native XCTest covers Keychain round trips, empty-token validation, and error
mapping. Run it from Xcode with the `Runner` scheme, or:

```bash
cd ios
xcodebuild test \
  -workspace Runner.xcworkspace \
  -scheme Runner \
  -destination "platform=iOS Simulator,name=iPhone 16 Pro" \
  -only-testing:RunnerTests \
  CODE_SIGNING_ALLOWED=NO
```

## Continuous integration

The [iOS verify workflow](.github/workflows/ios-verify.yml) runs on every push
and pull request. For both an iPhone and an iPad simulator it:

1. Checks formatting and runs `flutter analyze` and `flutter test`.
2. Installs CocoaPods and runs the native XCTest suite.
3. Builds the simulator app.
4. Boots the simulator, installs and launches the app.
5. Sends the confirmation/status pushes and the deep link, capturing
   screenshots and a short video.

Screenshots and videos are attached to each workflow run as
`ios-evidence-iPhone` and `ios-evidence-iPad` artifacts. Open the
[Actions tab](https://github.com/RomanGurun/customerbookingapp/actions/workflows/ios-verify.yml)
and download the artifact from a run to inspect them.

## Documentation

- [INTERVIEWER_GUIDE.md](INTERVIEWER_GUIDE.md) — technical project overview, flows, native parity, testing, and trade-offs for interviewers/reviewers.
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — architecture layers, state management rationale, offline & realtime design.
- [docs/DEMO.md](docs/DEMO.md) — 3-minute interactive walkthrough script.

## Known limitations

- The repository ships with mock data only; there is no backend in this repo.
- Native secure storage, location, and OS notification bridges run on iOS and Android. Desktop and web targets fall back to in-memory/no-op implementations.
- Remote APNs/FCM delivery requires a signed provisioning profile or push server; simulator/emulator testing works via bundled in-app notifications (`Simulate … update`, `Test background push (5s)`) or iOS `xcrun simctl push`.
- The CI evidence video is a short launch/push/deep-link capture; the full walkthrough is recorded locally as described in the demo guide.
