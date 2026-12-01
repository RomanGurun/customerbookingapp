import 'package:equatable/equatable.dart';

import 'booking_status.dart';
import 'json_helpers.dart';
import 'slot.dart';

class BookingStatusChange extends Equatable {
  const BookingStatusChange({
    required this.status,
    required this.changedAt,
    this.note = '',
  });

  factory BookingStatusChange.fromJson(Map<String, dynamic> json) {
    return BookingStatusChange(
      status: BookingStatusX.fromWire(stringOf(json, 'status')),
      changedAt: dateOf(json['changed_at'] ?? json['updated_at']),
      note: stringOf(json, 'note'),
    );
  }

  final BookingStatus status;
  final DateTime changedAt;
  final String note;

  Map<String, dynamic> toJson() => {
        'status': status.wireValue,
        'changed_at': changedAt.toIso8601String(),
        'note': note,
      };

  @override
  List<Object?> get props => [status, changedAt, note];
}

class Booking extends Equatable {
  const Booking({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    required this.customerName,
    required this.date,
    required this.slot,
    required this.status,
    required this.notes,
    required this.address,
    required this.createdAt,
    required this.updatedAt,
    required this.timeline,
  });

  factory Booking.fromJson(Map<String, dynamic> json) {
    final timeline = (json['timeline'] as List<dynamic>? ?? const [])
        .map((item) => BookingStatusChange.fromJson(mapOf(item)))
        .toList();

    return Booking(
      id: stringOf(json, 'id'),
      serviceId: stringOf(json, 'service_id'),
      serviceName: stringOf(json, 'service_name', fallback: 'Service'),
      customerName: stringOf(json, 'customer_name', fallback: 'Customer'),
      date: dateOf(json['date']),
      slot: Slot.fromJson(mapOf(json['slot'])),
      status: BookingStatusX.fromWire(
          stringOf(json, 'status', fallback: 'PENDING')),
      notes: stringOf(json, 'notes'),
      address: stringOf(json, 'address'),
      createdAt: dateOf(json['created_at']),
      updatedAt: dateOf(json['updated_at'] ?? json['created_at']),
      timeline: timeline,
    );
  }

  final String id;
  final String serviceId;
  final String serviceName;
  final String customerName;
  final DateTime date;
  final Slot slot;
  final BookingStatus status;
  final String notes;
  final String address;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<BookingStatusChange> timeline;

  Booking copyWith({
    BookingStatus? status,
    DateTime? updatedAt,
    List<BookingStatusChange>? timeline,
  }) {
    return Booking(
      id: id,
      serviceId: serviceId,
      serviceName: serviceName,
      customerName: customerName,
      date: date,
      slot: slot,
      status: status ?? this.status,
      notes: notes,
      address: address,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      timeline: timeline ?? this.timeline,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'service_id': serviceId,
        'service_name': serviceName,
        'customer_name': customerName,
        'date': date.toIso8601String(),
        'slot': slot.toJson(),
        'status': status.wireValue,
        'notes': notes,
        'address': address,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'timeline': timeline.map((item) => item.toJson()).toList(),
      };

  @override
  List<Object?> get props => [id, status, updatedAt];
}
