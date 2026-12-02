import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/app.dart';
import 'package:customer_booking/core/auth/unauthorized_bus.dart';
import 'package:customer_booking/core/connectivity/connectivity_service.dart';
import 'package:customer_booking/data/native/location_service.dart';
import 'package:customer_booking/data/native/native_events.dart';
import 'package:customer_booking/data/native/notification_service.dart';
import 'package:customer_booking/data/realtime/realtime_client.dart';
import 'package:customer_booking/data/remote/mock/mock_repository.dart';
import 'package:customer_booking/data/secure_token_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('401 unauthorized event logs user out to login screen',
      (tester) async {
    final tokenStore = SecureTokenStore(enablePlatform: false);
    await tokenStore.saveToken('jwt-existing');
    final realtime = MockRealtimeClient();
    final unauthorizedBus = UnauthorizedBus();
    addTearDown(() async {
      realtime.dispose();
      unauthorizedBus.dispose();
    });

    await tester.pumpWidget(
      ServeEasyApp(
        repository: MockRepository(
          tokenStore: tokenStore,
          realtime: realtime,
          latency: Duration.zero,
        ),
        cache: null,
        tokenStore: tokenStore,
        connectivity: ConnectivityService(),
        unauthorizedBus: unauthorizedBus,
        location: LocationService(enablePlatform: false),
        nativeEvents: NativeEventBridge(enablePlatform: false),
        notifications: NotificationService(enablePlatform: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Services'), findsWidgets);

    unauthorizedBus.fire();
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(await tokenStore.readToken(), isNull);
  });

  testWidgets('cold-start deep link opens booking once session resolves',
      (tester) async {
    const eventsChannel = EventChannel('com.serveeasy/events');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      eventsChannel,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          scheduleMicrotask(() {
            sink.success(<String, dynamic>{
              'native_event': 'deep_link_opened',
              'url': 'serveeasy://bookings/b2',
              'booking_id': 'b2',
            });
          });
        },
      ),
    );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(eventsChannel, null);
    });

    final tokenStore = SecureTokenStore(enablePlatform: false);
    await tokenStore.saveToken('jwt-existing');
    final realtime = MockRealtimeClient();
    final unauthorizedBus = UnauthorizedBus();
    addTearDown(() async {
      realtime.dispose();
      unauthorizedBus.dispose();
    });

    await tester.pumpWidget(
      ServeEasyApp(
        repository: MockRepository(
          tokenStore: tokenStore,
          realtime: realtime,
          latency: Duration.zero,
        ),
        cache: null,
        tokenStore: tokenStore,
        connectivity: ConnectivityService(),
        unauthorizedBus: unauthorizedBus,
        location: LocationService(enablePlatform: false),
        nativeEvents:
            NativeEventBridge(channel: eventsChannel, enablePlatform: true),
        notifications: NotificationService(enablePlatform: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Booking details'), findsOneWidget);
    expect(find.text('#b2'), findsOneWidget);
  });

  testWidgets('foreground notification snackbar opens target booking on View',
      (tester) async {
    const eventsChannel = EventChannel('com.serveeasy/events.fg');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      eventsChannel,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          scheduleMicrotask(() {
            sink.success(<String, dynamic>{
              'native_event': 'notification_received',
              'type': 'status_changed',
              'booking_id': 'b2',
              'title': 'Booking confirmed',
              'body': 'Your AC repair booking (#b2) is now confirmed.',
            });
          });
        },
      ),
    );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(eventsChannel, null);
    });

    final tokenStore = SecureTokenStore(enablePlatform: false);
    await tokenStore.saveToken('jwt-existing');
    final realtime = MockRealtimeClient();
    final unauthorizedBus = UnauthorizedBus();
    addTearDown(() async {
      realtime.dispose();
      unauthorizedBus.dispose();
    });

    await tester.pumpWidget(
      ServeEasyApp(
        repository: MockRepository(
          tokenStore: tokenStore,
          realtime: realtime,
          latency: Duration.zero,
        ),
        cache: null,
        tokenStore: tokenStore,
        connectivity: ConnectivityService(),
        unauthorizedBus: unauthorizedBus,
        location: LocationService(enablePlatform: false),
        nativeEvents:
            NativeEventBridge(channel: eventsChannel, enablePlatform: true),
        notifications: NotificationService(enablePlatform: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('View'), findsOneWidget);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();

    expect(find.text('Booking details'), findsOneWidget);
    expect(find.text('#b2'), findsOneWidget);
  });
}
