import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/data/models/booking.dart';
import 'package:customer_booking/data/models/booking_status.dart';
import 'package:customer_booking/data/realtime/booking_event.dart';
import 'package:customer_booking/data/realtime/realtime_client.dart';
import 'package:customer_booking/data/remote/mock/mock_data.dart';
import 'package:customer_booking/data/remote/mock/mock_repository.dart';
import 'package:customer_booking/data/secure_token_store.dart';
import 'package:customer_booking/state/bookings/bookings_cubit.dart';
import 'package:customer_booking/state/bookings/bookings_state.dart';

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

  BookingsCubit cubitWithFirstBooking() {
    final booking = Booking.fromJson(buildMockBookings().first);
    return BookingsCubit.withState(
      initialState: BookingsState(
        status: BookingsStatus.success,
        items: [booking],
      ),
      repository: repository,
    );
  }

  test('live status event updates the booking and its timeline', () async {
    final cubit = cubitWithFirstBooking();
    addTearDown(cubit.close);
    final updatedAt = DateTime(2026, 1, 1, 12);

    realtime.emit(BookingStatusEvent(
      bookingId: 'b1',
      status: BookingStatus.confirmed,
      updatedAt: updatedAt,
    ));
    await Future<void>.delayed(Duration.zero);

    final booking = cubit.state.items.single;
    expect(booking.status, BookingStatus.confirmed);
    expect(booking.updatedAt, updatedAt);
    expect(booking.timeline.last.status, BookingStatus.confirmed);
    expect(booking.timeline.last.note, 'Live update');
  });

  test('repeated live events do not duplicate timeline entries', () async {
    final cubit = cubitWithFirstBooking();
    addTearDown(cubit.close);
    final event = BookingStatusEvent(
      bookingId: 'b1',
      status: BookingStatus.confirmed,
      updatedAt: DateTime(2026, 1, 1, 12),
    );

    realtime.emit(event);
    await Future<void>.delayed(Duration.zero);
    realtime.emit(event);
    await Future<void>.delayed(Duration.zero);

    final confirmed = cubit.state.items.single.timeline
        .where((change) => change.status == BookingStatus.confirmed);
    expect(confirmed.length, 1);
  });

  test('events for other bookings are ignored', () async {
    final cubit = cubitWithFirstBooking();
    addTearDown(cubit.close);

    realtime.emit(BookingStatusEvent(
      bookingId: 'b2',
      status: BookingStatus.confirmed,
      updatedAt: DateTime(2026, 1, 1, 12),
    ));
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.items.single.status, BookingStatus.pending);
  });

  test('live event removes booking when it leaves the active status filter',
      () async {
    final booking = Booking.fromJson(buildMockBookings().first);
    final cubit = BookingsCubit.withState(
      initialState: BookingsState(
        status: BookingsStatus.success,
        filter: 'PENDING',
        items: [booking],
      ),
      repository: repository,
    );
    addTearDown(cubit.close);

    realtime.emit(BookingStatusEvent(
      bookingId: 'b1',
      status: BookingStatus.confirmed,
      updatedAt: DateTime(2026, 1, 1, 12),
    ));
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.items, isEmpty);
  });
}
