import 'package:flutter/material.dart';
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

    await tester.enterText(find.byType(TextField), 'Call on arrival');
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm booking'));
    await tester.pumpAndSettle();

    final bookings = await tester.runAsync(() => repository.getBookings());
    expect(bookings!.items.length, 6);
    expect(bookings.items.last.notes, 'Call on arrival');
    expect(pushedRoutes, ['/home', '/bookings/${bookings.items.last.id}']);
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

    await tester.tap(find.widgetWithText(FilledButton, 'Confirm booking'));
    await tester.pumpAndSettle();

    expect(find.text('This slot was just taken'), findsOneWidget);
  });
}
