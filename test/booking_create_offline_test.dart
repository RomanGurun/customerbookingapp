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
import 'package:customer_booking/ui/bookings/booking_create_page.dart';

class _OfflineCubit extends ConnectivityCubit {
  _OfflineCubit() : super(ConnectivityService()) {
    emit(false);
  }
}

class _OnlineCubit extends ConnectivityCubit {
  _OnlineCubit() : super(ConnectivityService()) {
    emit(true);
  }
}

void main() {
  testWidgets('offline booking blocks confirmation and explains why',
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
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<Repository>.value(value: repository),
            RepositoryProvider<NotificationService>.value(
              value: NotificationService(enablePlatform: false),
            ),
          ],
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => _OfflineCubit(),
            child: BookingCreatePage(
              args: {
                'serviceId': 's1',
                'serviceName': 'Deep cleaning',
                'slotId': 'slot-1-0-9',
                'date': DateTime.now().toIso8601String(),
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm booking'),
    );
    expect(button.onPressed, isNull);
    expect(find.text('Reconnect to confirm this booking.'), findsOneWidget);
    expect(
      find.text(
        'Offline — showing saved data. Some actions are disabled.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('confirm booking creates a booking and navigates to detail',
      (tester) async {
    final realtime = MockRealtimeClient();
    addTearDown(realtime.dispose);
    final repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );
    final slots = await tester.runAsync(
      () => repository.getSlots('s1', DateTime.now()),
    );
    final openSlot = slots!.firstWhere((slot) => slot.available);
    final pushedRoutes = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: (settings) {
          pushedRoutes.add(settings.name ?? '');
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => Scaffold(body: Text('route:${settings.name}')),
          );
        },
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<Repository>.value(value: repository),
            RepositoryProvider<NotificationService>.value(
              value: NotificationService(enablePlatform: false),
            ),
          ],
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => _OnlineCubit(),
            child: BookingCreatePage(
              args: {
                'serviceId': 's1',
                'serviceName': 'Deep cleaning',
                'slotId': openSlot.id,
                'date': openSlot.startTime.toIso8601String(),
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextField, 'Service address'),
      'Jhamsikhel, Ward 3, Lalitpur',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Notes for the provider'),
      'Call on arrival',
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Confirm booking'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm booking'));
    await tester.pumpAndSettle();

    final bookings = await tester.runAsync(() => repository.getBookings());
    expect(bookings!.items.length, 6);
    expect(bookings.items.first.notes, 'Call on arrival');
    expect(bookings.items.first.address, 'Jhamsikhel, Ward 3, Lalitpur');
    expect(pushedRoutes, ['/home', '/bookings/${bookings.items.first.id}']);
  });

  testWidgets('confirm booking surfaces 409 conflict without crashing',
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
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<Repository>.value(value: repository),
            RepositoryProvider<NotificationService>.value(
              value: NotificationService(enablePlatform: false),
            ),
          ],
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => _OnlineCubit(),
            child: BookingCreatePage(
              args: {
                'serviceId': 's1',
                'serviceName': 'Deep cleaning',
                'slotId': 'taken',
                'date': DateTime.now().toIso8601String(),
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Confirm booking'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm booking'));
    await tester.pumpAndSettle();

    expect(find.text('This slot was just taken'), findsOneWidget);
  });

  testWidgets('confirm booking automatically dispatches local notification',
      (tester) async {
    const channel = MethodChannel('test.booking_create.notifications');
    final calls = <MethodCall>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'requestPermission') return true;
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
    final slots = await tester.runAsync(
      () => repository.getSlots('s1', DateTime.now()),
    );
    final openSlot = slots!.firstWhere((slot) => slot.available);

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => Scaffold(body: Text('route:${settings.name}')),
        ),
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<Repository>.value(value: repository),
            RepositoryProvider<NotificationService>.value(
              value:
                  NotificationService(channel: channel, enablePlatform: true),
            ),
          ],
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => _OnlineCubit(),
            child: BookingCreatePage(
              args: {
                'serviceId': 's1',
                'serviceName': 'Deep cleaning',
                'slotId': openSlot.id,
                'date': openSlot.startTime.toIso8601String(),
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Confirm booking'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm booking'));
    await tester.pumpAndSettle();

    expect(
      calls.map((c) => c.method),
      containsAllInOrder(['requestPermission', 'showNotification']),
    );
    final showCall = calls.firstWhere((c) => c.method == 'showNotification');
    final args = Map<String, dynamic>.from(showCall.arguments as Map);
    expect(args['title'], 'Booking submitted');
    expect(args['delay_seconds'], 1);
    expect(args['deep_link'], startsWith('serveeasy://bookings/b'));
  });

  testWidgets('empty service address shows validation error', (tester) async {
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
              value: NotificationService(enablePlatform: false),
            ),
          ],
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => _OnlineCubit(),
            child: BookingCreatePage(
              args: {
                'serviceId': 's1',
                'serviceName': 'Deep cleaning',
                'slotId': 'slot-1-0-10',
                'date': DateTime.now().toIso8601String(),
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextField, 'Service address'),
      '   ',
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Confirm booking'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm booking'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter a service address.'), findsOneWidget);
  });
}
