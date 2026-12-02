import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/errors/failure.dart';
import 'package:customer_booking/data/models/booking_status.dart';
import 'package:customer_booking/data/realtime/booking_event.dart';
import 'package:customer_booking/data/realtime/realtime_client.dart';
import 'package:customer_booking/data/remote/mock/mock_repository.dart';
import 'package:customer_booking/data/secure_token_store.dart';

void main() {
  late SecureTokenStore tokenStore;
  late MockRealtimeClient realtime;
  late MockRepository repository;

  setUp(() {
    tokenStore = SecureTokenStore(enablePlatform: false);
    realtime = MockRealtimeClient();
    repository = MockRepository(
      tokenStore: tokenStore,
      realtime: realtime,
      latency: Duration.zero,
    );
  });

  tearDown(() => realtime.dispose());

  test('login succeeds and stores token through the token store', () async {
    final session = await repository.login(
      email: 'customer@serveeasy.test',
      password: 'Password123',
    );

    expect(session.user.role, 'CUSTOMER');
    expect(await tokenStore.readToken(), session.token);
  });

  test('login rejects invalid input with 400-style failure', () async {
    expect(
      () => repository.login(email: 'not-an-email', password: 'short'),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test('expired account returns 401-style failure', () async {
    expect(
      () => repository.login(
        email: 'expired@serveeasy.test',
        password: 'Password123',
      ),
      throwsA(isA<UnauthorizedFailure>()),
    );
  });

  test('missing service returns 404-style failure', () async {
    expect(
      () => repository.getService('missing'),
      throwsA(isA<NotFoundFailure>()),
    );
  });

  test('taken slot returns 409-style failure', () async {
    expect(
      () => repository.createBooking(
        serviceId: 's1',
        date: DateTime.now(),
        slotId: 'taken',
        notes: '',
      ),
      throwsA(isA<ConflictFailure>()),
    );
  });

  test('service list is paginated and filterable', () async {
    final firstPage = await repository.getServices(page: 1, size: 2);
    expect(firstPage.items.length, 2);
    expect(firstPage.total, 6);

    final filtered = await repository.getServices(q: 'AC');
    expect(filtered.items.single.name, 'AC repair');
  });

  test('cancel is rejected for completed bookings', () async {
    expect(
      () => repository.cancelBooking('b4'),
      throwsA(isA<ConflictFailure>()),
    );
  });

  test('cancelling an eligible booking emits a WebSocket event', () async {
    final eventFuture = repository.statusEvents.first;
    final updated = await repository.cancelBooking('b1');

    expect(updated.status, BookingStatus.cancelled);
    final event = await eventFuture.timeout(const Duration(seconds: 1));
    expect(event, isA<BookingStatusEvent>());
    expect(event.bookingId, 'b1');
    expect(event.status, BookingStatus.cancelled);
  });

  test('mock admin status change honours transition rules', () {
    expect(
      () => repository.emitMockStatus(
        bookingId: 'b4',
        status: BookingStatus.pending,
      ),
      throwsA(isA<ConflictFailure>()),
    );

    repository.emitMockStatus(
      bookingId: 'b1',
      status: BookingStatus.confirmed,
    );
  });

  test('upcoming filter returns pending, confirmed and in-progress bookings',
      () async {
    final upcoming = await repository.getBookings(status: 'UPCOMING');
    expect(upcoming.items.length, 3);
    expect(
      upcoming.items.map((item) => item.status),
      everyElement(isIn([
        BookingStatus.pending,
        BookingStatus.confirmed,
        BookingStatus.inProgress,
      ])),
    );
  });

  test('created booking saves custom service address', () async {
    final slots = await repository.getSlots('s1', DateTime.now());
    final openSlot = slots.firstWhere((slot) => slot.available);
    final created = await repository.createBooking(
      serviceId: 's1',
      date: openSlot.startTime,
      slotId: openSlot.id,
      notes: 'Ring bell',
      address: 'Patan Dhoka, Lalitpur',
    );

    expect(created.address, 'Patan Dhoka, Lalitpur');
  });
}
