# Architecture

ServeEasy keeps Flutter responsible for product behaviour and Swift responsible
for the platform capabilities iOS does not expose safely or natively enough in
Dart. The two sides meet at a small set of named channels, so replacing the
mock repository or the native modules does not leak into the UI.

## Layers

```text
UI (lib/ui)
  pages, shared widgets, theme, navigation
        |
State (lib/state)
  Cubits: session, services, service detail, bookings, booking detail,
  connectivity
        |
Domain (lib/domain)
  booking status transitions and cancellation rules
        |
Data (lib/data)
  Repository contract, mock/real implementations, models, Hive cache,
  secure token store, realtime client, native channel wrappers
        |
Platform
  Dio + WebSocket (real mode) or in-app mock repository/WebSocket (default)
  Swift: Keychain, Core Location, MapKit, APNs, deep links
```

`ServeEasyApp` builds the dependencies in `main.dart`, provides them through
`MultiRepositoryProvider`/`MultiBlocProvider`, listens for authenticated-to-unauthenticated
transitions (including `401` responses via `UnauthorizedBus`), and wires
`NativeEventCoordinator` above `MaterialApp` so push and deep-link events can
queue during cold start and route once the session check finishes.

## State management choice

ServeEasy uses `flutter_bloc` with **Cubit** rather than full `Bloc`, `Riverpod`,
or `Provider`:

- **Why Cubit**: Booking and catalogue flows map cleanly to explicit method calls
  (`load`, `refresh`, `setPriceRange`, `cancel`) emitting immutable `Equatable`
  states without the boilerplate of separate event classes for simple CRUD screens.
- **Testability and boundaries**: Cubits depend only on the abstract `Repository`
  interface, so unit tests verify state transitions, error states, and real-time
  WebSocket merges synchronously with `MockRepository` and zero UI pumping.
- **Scaling to 30+ screens**: Only cross-cutting app state (`SessionCubit`,
  `ConnectivityCubit`) lives above `MaterialApp`. Screen-level Cubits
  (`ServicesCubit`, `ServiceDetailCubit`, `BookingsCubit`, `BookingDetailCubit`)
  are scoped to their page or route subtree and disposed automatically when popped,
  avoiding global provider bloat. Feature modules stay isolated by domain (`auth`,
  `services`, `bookings`) while sharing `Failure` and `Repository` abstractions.

## Data flow

1. A page calls a Cubit method.
2. The Cubit calls the `Repository` interface and emits loading, data, empty, or
   failure states.
3. `RepositoryFactory` chooses the implementation once at startup:
   - `API_BASE_URL=mock` (default): `MockRepository` + `MockRealtimeClient`.
   - Any other value: `ApiRepository` + `WebSocketRealtimeClient`.
4. Real mode uses Dio with `AuthInterceptor`, which attaches the token and
   notifies `UnauthorizedBus` on `401`.
5. Status events from either realtime client are merged into the booking list
   and detail Cubits by booking id.

Both repositories implement the same contract, including device registration,
so the UI and tests do not branch on mock versus real mode. The only deliberate
exception is `supportsMockStatus`, which exposes the demo-only "Simulate …"
button when the mock repository is active.

## Native bridge

`ios/Runner/AppDelegate.swift` registers `NativeBridge.shared` once and forwards
APNs callbacks and URLs. `NativeBridge` owns every channel:

- Keychain (`MethodChannel`): `saveToken`, `readToken`, `deleteToken`. Items use
  `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` and are not synchronizable.
- Location (`MethodChannel` + `EventChannel`): one-shot fixes for distance
  sorting and a cancellable stream while the nearby map is visible. Swift owns
  authorization and timeouts; business rules stay in Dart.
- Notifications (`MethodChannel`): request permission, read status, open
  Settings. The delegate is installed at launch but authorization is requested
  after the first successful booking.
- Events (`EventChannel`): push token, push received/opened, registration
  failures, and deep links. Events are queued (up to ten) until Dart subscribes,
  which covers notification taps during a cold start.
- Map (`UiKitView`): `MapViewFactory`/`MapPlatformView` render a real `MKMapView`
  with multiple annotations and report the tapped service id back to Dart.

Errors cross the boundary as `FlutterError` with stable codes such as
`KEYCHAIN_ERROR`, `PERMISSION_DENIED`, and `LOCATION_UNAVAILABLE`. Dart maps them
to typed `Failure` subclasses.

## Offline behaviour

- Hive stores the service list, booking list, and last signed-in user.
- The JWT is never cached in Hive; it lives in the Keychain.
- On a network failure `ApiRepository` returns cached list/detail data when it
  is available, so screens remain readable.
- `ConnectivityCubit` drives offline banners, disables date/slot selection,
  blocks booking confirmation and cancellation while offline, and triggers
  open screens and `WebSocketRealtimeClient` to refresh/reconnect automatically
  when connectivity returns.
- Realtime reconnects with exponential backoff and jitter after a drop.

## Responsive layout

`ResponsiveSplitView` switches to master/detail at 600dp. The master pane is
300dp between 600dp and 900dp (iPad portrait next to the navigation rail) and
380dp above that. Below 600dp the list is shown alone and detail pages are
pushed. `HomePage` uses a `NavigationRail` at 720dp and a bottom navigation bar
on phones.

## Testing strategy

- Domain rules and model parsing are pure Dart tests.
- `MockRepository` is exercised directly for filtering, pagination, conflicts,
  and error paths.
- Cubit tests cover loading/error/empty transitions and realtime merges.
- Widget tests cover the split layout, phone navigation, offline blocking, and
  the mock live-status control.
- Native XCTest covers Keychain round trips, empty-token validation, and error
  mapping without requiring a running Flutter engine.

## Trade-offs

- The mock repository is intentionally in-app rather than a local HTTP server:
  it keeps `flutter run` and widget tests dependency-free, at the cost of not
  exercising Dio in mock mode.
- The native modules use the classic `AppDelegate` lifecycle. Flutter's default
  scene-based template is not required for these channels on iOS 13+.
- CI pins Flutter 3.41.9 because newer releases deprecate `package:flutter/material.dart`
  in favour of `material_ui`; the pin keeps the analyze gate meaningful until
  that migration is scheduled.
- The CI capture is a short simulator clip. A full narrated demo is recorded
  locally (see [DEMO.md](DEMO.md)) because simulator recordings produced by CI
  cannot include a person narrating or tapping through the whole flow.
