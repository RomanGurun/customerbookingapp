import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors/failure.dart';
import '../../data/repository.dart';
import 'services_state.dart';

class ServicesCubit extends Cubit<ServicesState> {
  ServicesCubit({required this.repository, required this.location})
      : super(const ServicesState()) {
    load();
  }

  final Repository repository;
  final Future<({double lat, double lng})?> Function() location;

  int _loadId = 0;
  Timer? _debounce;
  Completer<void>? _debounceCompleter;

  Future<void> load({int page = 1}) async {
    final id = ++_loadId;
    emit(state.copyWith(
      status: page == 1 ? ServicesStatus.loading : state.status,
      offline: false,
      message: '',
    ));

    // Location is best-effort: a denial must not block the catalogue.
    ({double lat, double lng})? coords;
    if (state.sortByDistance) {
      try {
        coords = await location();
      } on Object catch (_) {
        coords = null;
      }
    }

    try {
      final result = await repository.getServices(
        page: page,
        q: state.query.trim().isEmpty ? null : state.query.trim(),
        category: state.category,
        minPrice: state.minPrice,
        maxPrice: state.maxPrice,
        lat: coords?.lat,
        lng: coords?.lng,
        sortByDistance: state.sortByDistance && coords != null,
      );
      if (id != _loadId) return;
      emit(state.copyWith(
        status: ServicesStatus.success,
        items: page == 1 ? result.items : [...state.items, ...result.items],
        page: result.page,
        hasMore: result.items.isNotEmpty && page * 20 < result.total,
      ));
    } on Failure catch (failure) {
      if (id != _loadId) return;
      emit(state.copyWith(
        status: ServicesStatus.failure,
        offline: failure is NetworkFailure,
        message: failure.message,
      ));
    }
  }

  Future<void> refresh() => load(page: 1);

  Future<void> loadMore() {
    if (!state.hasMore || state.status == ServicesStatus.loading) {
      return Future<void>.value();
    }
    return load(page: state.page + 1);
  }

  Future<void> setQuery(String value) {
    emit(state.copyWith(query: value));
    _debounce?.cancel();
    final previous = _debounceCompleter;
    if (previous != null && !previous.isCompleted) {
      previous.complete();
    }
    final completer = Completer<void>();
    _debounceCompleter = completer;
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      await refresh();
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  Future<void> setCategory(String value) async {
    emit(state.copyWith(category: value));
    await refresh();
  }

  Future<void> setPriceRange(double? min, double? max) async {
    emit(state.copyWith(
      minPrice: min,
      maxPrice: max,
      clearMinPrice: min == null,
      clearMaxPrice: max == null,
    ));
    await refresh();
  }

  Future<void> setSortByDistance(bool value) async {
    emit(state.copyWith(sortByDistance: value));
    await refresh();
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    final pending = _debounceCompleter;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
    return super.close();
  }
}
