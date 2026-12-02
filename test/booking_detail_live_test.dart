import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/connectivity/connectivity_service.dart';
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

    await tester.tap(find.text('Simulate confirmed update'));
    await tester.pumpAndSettle();

    expect(find.text('Confirmed'), findsWidgets);
    expect(find.text('Simulate in progress update'), findsOneWidget);

    await tester.tap(find.text('Simulate in progress update'));
    await tester.pumpAndSettle();

    expect(find.text('In progress'), findsWidgets);
    expect(find.text('Simulate completed update'), findsOneWidget);
  });
}
