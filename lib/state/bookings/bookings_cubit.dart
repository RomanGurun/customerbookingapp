import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors/failure.dart';
import '../../core/logger/app_logger.dart';
import '../../data/models/booking.dart';
import '../../data/models/booking_status.dart';
import '../../data/realtime/booking_event.dart';
import '../../data/repository.dart';
import 'bookings_state.dart';

class BookingsCubit extends Cubit<BookingsState> {
  BookingsCubit({required this.repository}) : super(const BookingsState()) {
    _eventSub = repository.statusEvents.listen(_onStatusEvent);
    load();
  }

  BookingsCubit.withState({
    required BookingsState initialState,
    required this.repository,
  }) : super(initialState) {
    _eventSub = repository.statusEvents.listen(_onStatusEvent);
  }

  final Repository repository;
  StreamSubscription<BookingStatusEvent>? _eventSub;

  Future<void> load({String? filter, int page = 1}) async {
    if (isClosed) return;
    final selected = filter ?? state.filter;
    emit(state.copyWith(
      status: page == 1 ? BookingsStatus.loading : state.status,
      filter: selected,
      offline: false,
      message: '',
    ));
    try {
      final result = await repository.getBookings(status: selected, page: page);
      if (isClosed) return;
      emit(state.copyWith(
        status: BookingsStatus.success,
        items: page == 1 ? result.items : [...state.items, ...result.items],
        page: result.page,
        hasMore: result.items.isNotEmpty && page * 20 < result.total,
        lastSynced: DateTime.now(),
      ));
    } on Failure catch (failure) {
      if (isClosed) return;
      emit(state.copyWith(
        status: BookingsStatus.failure,
        offline: failure is NetworkFailure,
        message: failure.message,
      ));
    }
  }

  Future<void> refresh() => load(page: 1);

  Future<void> loadMore() {
    if (!state.hasMore || state.status == BookingsStatus.loading) {
      return Future<void>.value();
    }
    return load(page: state.page + 1);
  }

  Future<void> setFilter(String filter) => load(filter: filter, page: 1);

  Future<Booking?> createBooking({
    required String serviceId,
    required DateTime date,
    required String slotId,
    required String notes,
  }) async {
    try {
      final booking = await repository.createBooking(
        serviceId: serviceId,
        date: date,
        slotId: slotId,
        notes: notes,
      );
      if (isClosed) return booking;
      await refresh();
      return booking;
    } on Failure catch (failure) {
      if (isClosed) return null;
      emit(state.copyWith(
          message: failure.message, offline: failure is NetworkFailure));
      return null;
    }
  }

  Future<bool> cancel(String id) async {
    try {
      await repository.cancelBooking(id);
      if (isClosed) return true;
      await refresh();
      return true;
    } on Failure catch (failure) {
      if (isClosed) return false;
      emit(state.copyWith(
          message: failure.message, offline: failure is NetworkFailure));
      return false;
    }
  }

  bool _matchesFilter(BookingStatus status, String filter) {
    if (filter == 'ALL') return true;
    if (filter == 'UPCOMING') {
      return status == BookingStatus.pending ||
          status == BookingStatus.confirmed ||
          status == BookingStatus.inProgress;
    }
    return status.wireValue == filter;
  }

  void _onStatusEvent(BookingStatusEvent event) {
    if (isClosed) return;
    AppLogger.instance.info(
      'Live status ${event.bookingId} -> ${event.status.wireValue}',
      tag: 'ws',
    );
    final index = state.items.indexWhere((item) => item.id == event.bookingId);
    final matchesFilter = _matchesFilter(event.status, state.filter);
    if (index == -1) {
      if (matchesFilter) {
        unawaited(refresh());
      }
      return;
    }
    if (!matchesFilter) {
      final items = List<Booking>.of(state.items)..removeAt(index);
      emit(state.copyWith(items: items, lastSynced: DateTime.now()));
      return;
    }
    final current = state.items[index];
    final timeline = List<BookingStatusChange>.of(current.timeline);
    if (timeline.isEmpty || timeline.last.status != event.status) {
      timeline.add(BookingStatusChange(
        status: event.status,
        changedAt: event.updatedAt,
        note: 'Live update',
      ));
    }
    final updated = current.copyWith(
      status: event.status,
      updatedAt: event.updatedAt,
      timeline: timeline,
    );
    final items = List<Booking>.of(state.items);
    items[index] = updated;
    emit(state.copyWith(items: items, lastSynced: DateTime.now()));
  }

  @override
  Future<void> close() async {
    await _eventSub?.cancel();
    return super.close();
  }
}

extension BookingFilterX on BookingStatus {
  String get tabKey => wireValue;
}
