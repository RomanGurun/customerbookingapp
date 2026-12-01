import 'package:equatable/equatable.dart';

import '../../data/models/booking.dart';

enum BookingsStatus { initial, loading, success, failure }

class BookingsState extends Equatable {
  const BookingsState({
    this.status = BookingsStatus.initial,
    this.items = const [],
    this.filter = 'ALL',
    this.offline = false,
    this.message = '',
    this.lastSynced,
  });

  final BookingsStatus status;
  final List<Booking> items;
  final String filter;
  final bool offline;
  final String message;
  final DateTime? lastSynced;

  bool get isEmpty => status == BookingsStatus.success && items.isEmpty;

  BookingsState copyWith({
    BookingsStatus? status,
    List<Booking>? items,
    String? filter,
    bool? offline,
    String? message,
    DateTime? lastSynced,
  }) {
    return BookingsState(
      status: status ?? this.status,
      items: items ?? this.items,
      filter: filter ?? this.filter,
      offline: offline ?? this.offline,
      message: message ?? this.message,
      lastSynced: lastSynced ?? this.lastSynced,
    );
  }

  @override
  List<Object?> get props =>
      [status, items, filter, offline, message, lastSynced];
}
