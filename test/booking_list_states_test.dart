import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/connectivity/connectivity_service.dart';
import 'package:customer_booking/data/models/booking.dart';
import 'package:customer_booking/data/realtime/realtime_client.dart';
import 'package:customer_booking/data/remote/mock/mock_data.dart';
import 'package:customer_booking/data/remote/mock/mock_repository.dart';
import 'package:customer_booking/data/repository.dart';
import 'package:customer_booking/data/secure_token_store.dart';
import 'package:customer_booking/state/bookings/bookings_cubit.dart';
import 'package:customer_booking/state/bookings/bookings_state.dart';
import 'package:customer_booking/state/connectivity/connectivity_cubit.dart';
import 'package:customer_booking/ui/bookings/bookings_page.dart';

void main() {
  late MockRealtimeClient realtime;
  late MockRepository repository;

  setUp(() {
    realtime = MockRealtimeClient();
    repository = MockRepository(
      tokenStore: SecureTokenStore(enablePlatform: false),
      realtime: realtime,
      latency: Duration.zero,
    );
  });

  tearDown(() => realtime.dispose());

  Future<void> pumpPage(WidgetTester tester, BookingsCubit cubit) {
    return tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<ConnectivityCubit>(
          create: (_) => ConnectivityCubit(ConnectivityService()),
          child: BookingsPage(cubit: cubit),
        ),
      ),
    );
  }

  testWidgets('booking list renders empty state', (tester) async {
    final cubit = BookingsCubit.withState(
      initialState: const BookingsState(
        status: BookingsStatus.success,
        items: [],
      ),
      repository: repository,
    );
    addTearDown(cubit.close);

    await pumpPage(tester, cubit);
    await tester.pump();

    expect(find.text('No bookings here yet'), findsOneWidget);
  });

  testWidgets('booking list renders bookings from state', (tester) async {
    final items = buildMockBookings().map(Booking.fromJson).toList();
    final cubit = BookingsCubit.withState(
      initialState: BookingsState(
        status: BookingsStatus.success,
        items: items,
      ),
      repository: repository,
    );
    addTearDown(cubit.close);

    await pumpPage(tester, cubit);
    await tester.pump();

    expect(find.text('My bookings'), findsOneWidget);
    expect(items.first.serviceName, isNotEmpty);
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('split view switches booking details when another item is tapped',
      (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: RepositoryProvider<Repository>.value(
          value: repository,
          child: BlocProvider<ConnectivityCubit>(
            create: (_) => ConnectivityCubit(ConnectivityService()),
            child: const BookingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Deep cleaning'));
    await tester.pumpAndSettle();
    expect(find.text('#b1'), findsOneWidget);

    await tester.tap(find.text('AC repair'));
    await tester.pumpAndSettle();
    expect(find.text('#b2'), findsOneWidget);
  });
}
