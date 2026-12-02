# Demo guide

A three-minute walkthrough that covers the customer journey, the mock live
status update, push notifications, and deep links. Record it on a Mac with Xcode
installed; CI only captures a short automated simulator clip.

## Before recording

```bash
flutter pub get
cd ios && pod install && cd ..
flutter run -d "iPhone 16 Pro" --dart-define=API_BASE_URL=mock
```

- Use a clean install if you want the notification prompt and seeded data to
  start fresh: delete the app from the simulator, then run again.
- Sign in with `customer@serveeasy.test` / `Password123`.
- Keep a terminal open for the push and deep-link commands.
- For the push segment, press the simulator home shortcut so the app is in the
  background, then send the push and tap the banner.
- To show offline behaviour, disable the Mac's Wi-Fi (or use Network Link
  Conditioner) and return to the app. Re-enable it afterwards.

Recording options:

- **Narrated:** QuickTime Player → File → New Movie Recording → select the
  simulator window and your microphone.
- **Silent:** `xcrun simctl io booted recordVideo --codec=h264 demo.mp4`, then
  stop with `Ctrl-C`.

## Script

### 0:00 – 0:20 — Intro

Show the app on the simulator and say what it is:

> ServeEasy is a Flutter customer booking app with native Swift modules for
> Keychain, Core Location, MapKit, and push. It runs against a built-in mock
> backend, so the whole flow works offline.

### 0:20 – 0:40 — Sign in

Enter `customer@serveeasy.test` and `Password123`, tap **Sign in**. Point out
that the session is restored on relaunch and the JWT is stored in the iOS
Keychain rather than Hive.

### 0:40 – 1:05 — Browse and filter services

On **Services**:

1. Type `clean` in search.
2. Clear it, then switch between the category and price-range filters.
3. Tap **Nearest** to sort by distance; this uses the native Core Location fix.

Mention that failed requests fall back to cached results.

### 1:05 – 1:35 — Service detail and map

Open **Deep cleaning** (or switch to the **Nearby** tab for the multi-pin map):

- Scroll the provider location `MKMapView` on the detail screen (or tap pins on **Nearby** to jump into a provider).
- Pick an available date and slot.
- Tap a slot to open the booking confirmation screen.

### 1:35 – 2:00 — Confirm a booking

1. Add a short note, tap **Confirm booking**, and allow notifications when the
   prompt appears. Explain that permission is requested after the first booking so
   the user sees context, not a prompt at launch. Once granted, the app opens
   directly on the newly created booking's detail screen and automatically
   triggers an OS booking-submitted notification banner.

### 2:00 – 2:30 — Booking status and mock WebSocket

From the newly created booking detail screen (or **Bookings** → any booking):

1. Show the status timeline.
2. Tap **Simulate confirmed update** (visible only in mock mode). The status
   chip and timeline update immediately through the mock WebSocket **and** fire
   an automatic OS notification banner on both iOS and Android (no Terminal
   commands required).
3. Continue with **Simulate in progress update**.
4. Navigate back to **Bookings** (try the **Upcoming** filter) and optionally
   open seeded booking **b1** to cancel it and show confirmation + transition
   rules.

### 2:30 – 2:50 — Background push and deep link

Without Terminal, tap **Test background push (5s)** inside the mock WebSocket
card and press Home (`Cmd+Shift+H` on iOS or Home on Android). Five seconds
later, tap the OS notification banner to resume the app straight onto that
booking via `serveeasy://bookings/{id}`.

You can also trigger simulated APNs payloads manually from Terminal on iOS:

```bash
xcrun simctl push booted com.example.serveEasy apns/status_changed.apns
```

Tap the notification to open booking **b2** through `serveeasy://bookings/b2`,
or exercise the URL directly:

```bash
xcrun simctl openurl booted "serveeasy://bookings/b2"
```

### 2:50 – 3:00 — Offline and iPad

Turn off Wi-Fi and pull to refresh: cached services and bookings remain
readable, and booking actions are disabled with an offline banner. Re-enable
Wi-Fi to show automatic refresh recovery.

If time allows, launch the same build on an iPad simulator and show the
master/detail split layout in portrait.

## What to highlight

- The UI depends on the `Repository` interface; mock and real API modes share
  the same screens and Cubits.
- Native values flow over named Method/Event channels, and errors keep stable
  codes (`KEYCHAIN_ERROR`, `PERMISSION_DENIED`, `LOCATION_UNAVAILABLE`).
- Cached lists and detail pages keep the app usable without a network, while
  the Keychain keeps tokens out of Hive.
- iPad uses a split view with a compact master pane in portrait; phones push
  detail pages.

## Automated evidence

The [iOS verify workflow](../.github/workflows/ios-verify.yml) runs the test
suites and captures launch, push, deep-link, and status screenshots plus a short
video for both simulators. Download the `ios-evidence-iPhone` and
`ios-evidence-iPad` artifacts from the
[Actions tab](https://github.com/RomanGurun/customerbookingapp/actions/workflows/ios-verify.yml).
