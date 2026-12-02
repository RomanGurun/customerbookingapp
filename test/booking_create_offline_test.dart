import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/connectivity/connectivity_service.dart';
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
        home: RepositoryProvider<Repository>.value(
          value: repository,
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
}
