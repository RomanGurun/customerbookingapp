import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors/failure.dart';
import '../../data/models/booking.dart';
import '../../data/realtime/booking_event.dart';
import '../../data/repository.dart';

enum BookingDetailStatus { loading, success, failure }

class BookingDetailState extends Equatable {
  const BookingDetailState({
    this.status = BookingDetailStatus.loading,
    this.booking,
    this.message = '',
    this.offline = false,
    this.cancelling = false,
  });

  final BookingDetailStatus status;
  final Booking? booking;
  final String message;
  final bool offline;
  final bool cancelling;

  @override
  List<Object?> get props => [status, booking, message, offline, cancelling];
}

class BookingDetailCubit extends Cubit<BookingDetailState> {
  BookingDetailCubit({required this.repository, required this.bookingId})
      : super(const BookingDetailState()) {
    _eventSub = repository.statusEvents.listen(_onEvent);
    load();
  }

  final Repository repository;
  final String bookingId;
  StreamSubscription<BookingStatusEvent>? _eventSub;

  Future<void> load() async {
    if (isClosed) return;
    emit(const BookingDetailState(status: BookingDetailStatus.loading));
    try {
      final booking = await repository.getBooking(bookingId);
      if (isClosed) return;
      emit(BookingDetailState(
        status: BookingDetailStatus.success,
        booking: booking,
      ));
    } on Failure catch (failure) {
      if (isClosed) return;
      emit(BookingDetailState(
        status: BookingDetailStatus.failure,
        message: failure.message,
        offline: failure is NetworkFailure,
      ));
    }
  }

  Future<bool> cancel() async {
    if (isClosed) return false;
    emit(BookingDetailState(
      status: state.status,
      booking: state.booking,
      message: '',
      offline: state.offline,
      cancelling: true,
    ));
    try {
      final updated = await repository.cancelBooking(bookingId);
      if (isClosed) return false;
      emit(BookingDetailState(
        status: BookingDetailStatus.success,
        booking: updated,
      ));
      return true;
    } on Failure catch (failure) {
      if (isClosed) return false;
      emit(BookingDetailState(
        status: BookingDetailStatus.success,
        booking: state.booking,
        message: failure.message,
        offline: failure is NetworkFailure,
      ));
      return false;
    }
  }

  void _onEvent(BookingStatusEvent event) {
    if (event.bookingId != bookingId || state.booking == null) return;
    final current = state.booking!;
    final timeline = List<BookingStatusChange>.of(current.timeline);
    if (timeline.isEmpty || timeline.last.status != event.status) {
      timeline.add(BookingStatusChange(
        status: event.status,
        changedAt: event.updatedAt,
        note: 'Live update',
      ));
    }
    emit(BookingDetailState(
      status: BookingDetailStatus.success,
      booking: current.copyWith(
        status: event.status,
        updatedAt: event.updatedAt,
        timeline: timeline,
      ),
    ));
  }

  @override
  Future<void> close() async {
    await _eventSub?.cancel();
    return super.close();
  }
}
