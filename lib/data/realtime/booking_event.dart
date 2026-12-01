import 'package:equatable/equatable.dart';

import '../models/booking_status.dart';
import '../models/json_helpers.dart';

class BookingStatusEvent extends Equatable {
  const BookingStatusEvent({
    required this.bookingId,
    required this.status,
    required this.updatedAt,
    this.type = 'status_changed',
  });

  factory BookingStatusEvent.fromJson(Map<String, dynamic> json) {
    return BookingStatusEvent(
      bookingId: stringOf(json, 'booking_id'),
      status: BookingStatusX.fromWire(
          stringOf(json, 'status', fallback: 'PENDING')),
      updatedAt: dateOf(json['updated_at'] ?? DateTime.now().toIso8601String()),
      type: stringOf(json, 'type', fallback: 'status_changed'),
    );
  }

  final String bookingId;
  final BookingStatus status;
  final DateTime updatedAt;
  final String type;

  Map<String, dynamic> toJson() => {
        'booking_id': bookingId,
        'status': status.wireValue,
        'updated_at': updatedAt.toIso8601String(),
        'type': type,
      };

  @override
  List<Object?> get props => [bookingId, status, updatedAt, type];
}
