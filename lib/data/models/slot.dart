import 'package:equatable/equatable.dart';

import 'booking_status.dart';
import 'json_helpers.dart';

class Slot extends Equatable {
  const Slot({
    required this.id,
    required this.startTime,
    required this.available,
  });

  factory Slot.fromJson(Map<String, dynamic> json) {
    return Slot(
      id: stringOf(json, 'id'),
      startTime: dateOf(json['start_time'] ?? json['startTime']),
      available: boolOf(json, 'available', fallback: true),
    );
  }

  final String id;
  final DateTime startTime;
  final bool available;

  Map<String, dynamic> toJson() => {
        'id': id,
        'start_time': startTime.toIso8601String(),
        'available': available,
      };

  @override
  List<Object?> get props => [id, startTime, available];
}

extension SlotListX on List<Slot> {
  List<Slot> get availableSlots => where((slot) => slot.available).toList();
}

// Keep the status import used by the domain layer when this file is exported.
typedef SlotStatus = BookingStatus;
