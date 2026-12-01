import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/errors/failure.dart';
import 'package:customer_booking/data/models/booking_status.dart';
import 'package:customer_booking/domain/booking_rules.dart';

void main() {
  group('BookingRules', () {
    test('pending can move to confirmed or cancelled only', () {
      expect(
        BookingRules.availableActions(BookingStatus.pending),
        [BookingStatus.confirmed, BookingStatus.cancelled],
      );
      expect(
          BookingRules.canTransition(
              BookingStatus.pending, BookingStatus.completed),
          isFalse);
    });

    test('confirmed can move to in progress or cancelled only', () {
      expect(
        BookingRules.availableActions(BookingStatus.confirmed),
        [BookingStatus.inProgress, BookingStatus.cancelled],
      );
    });

    test('in progress can only complete', () {
      expect(
        BookingRules.availableActions(BookingStatus.inProgress),
        [BookingStatus.completed],
      );
    });

    test('completed and cancelled are final', () {
      expect(BookingStatus.completed.isFinal, isTrue);
      expect(BookingStatus.cancelled.isFinal, isTrue);
      expect(BookingRules.availableActions(BookingStatus.completed), isEmpty);
      expect(BookingRules.availableActions(BookingStatus.cancelled), isEmpty);
    });

    test('cancellation is only offered for pending and confirmed', () {
      expect(BookingRules.canCancel(BookingStatus.pending), isTrue);
      expect(BookingRules.canCancel(BookingStatus.confirmed), isTrue);
      expect(BookingRules.canCancel(BookingStatus.inProgress), isFalse);
      expect(BookingRules.canCancel(BookingStatus.completed), isFalse);
      expect(BookingRules.canCancel(BookingStatus.cancelled), isFalse);
    });

    test('assertTransition throws a typed conflict', () {
      expect(
        () => BookingRules.assertTransition(
          BookingStatus.completed,
          BookingStatus.pending,
        ),
        throwsA(isA<ConflictFailure>()),
      );
    });
  });
}
