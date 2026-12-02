import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/connectivity/connectivity_service.dart';
import 'package:customer_booking/data/native/notification_service.dart';
import 'package:customer_booking/data/realtime/realtime_client.dart';
import 'package:customer_booking/data/remote/mock/mock_repository.dart';
import 'package:customer_booking/data/repository.dart';
import 'package:customer_booking/data/secure_token_store.dart';
import 'package:customer_booking/state/connectivity/connectivity_cubit.dart';
import 'package:customer_booking/ui/bookings/booking_detail_page.dart';

void main() {
  testWidgets('mock live-update button moves the booking forward',
      (tester) async {
    final realtime = MockRealtimeClient();
    addTearDown(realtime.dispose);
    final repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<Repository>.value(
          value: repository,
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => ConnectivityCubit(ConnectivityService()),
            child: const Scaffold(
              body: BookingDetailView(bookingId: 'b1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Simulate confirmed update'), findsOneWidget);

    await tester.ensureVisible(find.text('Simulate confirmed update'));
    await tester.tap(find.text('Simulate confirmed update'));
    await tester.pumpAndSettle();

    expect(find.text('Confirmed'), findsWidgets);
    expect(find.text('Simulate in progress update'), findsOneWidget);

    await tester.ensureVisible(find.text('Simulate in progress update'));
    await tester.tap(find.text('Simulate in progress update'));
    await tester.pumpAndSettle();

    expect(find.text('In progress'), findsWidgets);
    expect(find.text('Simulate completed update'), findsOneWidget);
  });

  testWidgets(
      'live update and background push buttons trigger OS notifications',
      (tester) async {
    const channel = MethodChannel('test.booking_detail.notifications');
    final shownPayloads = <Map<String, dynamic>>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getStatus') return 'authorized';
      if (call.method == 'showNotification') {
        shownPayloads.add(Map<String, dynamic>.from(call.arguments as Map));
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final realtime = MockRealtimeClient();
    addTearDown(realtime.dispose);
    final repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<Repository>.value(value: repository),
            RepositoryProvider<NotificationService>.value(
              value:
                  NotificationService(channel: channel, enablePlatform: true),
            ),
          ],
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => ConnectivityCubit(ConnectivityService()),
            child: const Scaffold(
              body: BookingDetailView(bookingId: 'b1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Simulate confirmed update'));
    await tester.tap(find.text('Simulate confirmed update'));
    await tester.pumpAndSettle();

    expect(shownPayloads, hasLength(1));
    expect(shownPayloads.first['booking_id'], 'b1');
    expect(shownPayloads.first['title'], 'Booking confirmed');
    expect(shownPayloads.first['delay_seconds'], 0);

    await tester.ensureVisible(find.text('Test background push (5s)'));
    await tester.tap(find.text('Test background push (5s)'));
    await tester.pumpAndSettle();

    expect(shownPayloads, hasLength(2));
    expect(shownPayloads.last['booking_id'], 'b1');
    expect(shownPayloads.last['delay_seconds'], 5);
  });

  testWidgets('denied notifications show Settings prompt on live update',
      (tester) async {
    const channel = MethodChannel('test.booking_detail.notifications.denied');
    var openedSettings = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getStatus') return 'denied';
      if (call.method == 'openSettings') openedSettings = true;
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final realtime = MockRealtimeClient();
    addTearDown(realtime.dispose);
    final repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<Repository>.value(value: repository),
            RepositoryProvider<NotificationService>.value(
              value:
                  NotificationService(channel: channel, enablePlatform: true),
            ),
          ],
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => ConnectivityCubit(ConnectivityService()),
            child: const Scaffold(
              body: BookingDetailView(bookingId: 'b1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Simulate confirmed update'));
    await tester.tap(find.text('Simulate confirmed update'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(openedSettings, isTrue);
  });
}
