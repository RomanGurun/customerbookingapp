enum BookingStatus {
  pending,
  confirmed,
  inProgress,
  completed,
  cancelled,
}

extension BookingStatusX on BookingStatus {
  String get wireValue => switch (this) {
        BookingStatus.pending => 'PENDING',
        BookingStatus.confirmed => 'CONFIRMED',
        BookingStatus.inProgress => 'IN_PROGRESS',
        BookingStatus.completed => 'COMPLETED',
        BookingStatus.cancelled => 'CANCELLED',
      };

  String get label => switch (this) {
        BookingStatus.pending => 'Pending',
        BookingStatus.confirmed => 'Confirmed',
        BookingStatus.inProgress => 'In progress',
        BookingStatus.completed => 'Completed',
        BookingStatus.cancelled => 'Cancelled',
      };

  List<BookingStatus> get allowedNext => switch (this) {
        BookingStatus.pending => const [
            BookingStatus.confirmed,
            BookingStatus.cancelled,
          ],
        BookingStatus.confirmed => const [
            BookingStatus.inProgress,
            BookingStatus.cancelled,
          ],
        BookingStatus.inProgress => const [BookingStatus.completed],
        BookingStatus.completed => const [],
        BookingStatus.cancelled => const [],
      };

  bool get isFinal => allowedNext.isEmpty;

  bool get canCancel =>
      this == BookingStatus.pending || this == BookingStatus.confirmed;

  static BookingStatus fromWire(String value) => switch (value.toUpperCase()) {
        'PENDING' => BookingStatus.pending,
        'CONFIRMED' => BookingStatus.confirmed,
        'IN_PROGRESS' => BookingStatus.inProgress,
        'COMPLETED' => BookingStatus.completed,
        'CANCELLED' => BookingStatus.cancelled,
        _ => BookingStatus.pending,
      };
}
