import '../core/errors/failure.dart';
import '../data/models/booking_status.dart';

/// Business rules are kept in the domain layer and tested independently of UI.
abstract final class BookingRules {
  static const allowedTransitions = <BookingStatus, List<BookingStatus>>{
    BookingStatus.pending: [BookingStatus.confirmed, BookingStatus.cancelled],
    BookingStatus.confirmed: [
      BookingStatus.inProgress,
      BookingStatus.cancelled
    ],
    BookingStatus.inProgress: [BookingStatus.completed],
    BookingStatus.completed: [],
    BookingStatus.cancelled: [],
  };

  static bool canTransition(BookingStatus from, BookingStatus to) =>
      allowedTransitions[from]?.contains(to) ?? false;

  static bool canCancel(BookingStatus status) =>
      status == BookingStatus.pending || status == BookingStatus.confirmed;

  static void assertTransition(BookingStatus from, BookingStatus to) {
    if (!canTransition(from, to)) {
      throw ConflictFailure(
        'Cannot move booking from ${from.wireValue} to ${to.wireValue}',
      );
    }
  }

  static List<BookingStatus> availableActions(BookingStatus status) =>
      List<BookingStatus>.unmodifiable(allowedTransitions[status] ?? const []);
}
