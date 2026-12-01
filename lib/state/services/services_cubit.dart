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

  Future<void> setQuery(String value) async {
    emit(state.copyWith(query: value));
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await refresh();
  }

  Future<void> setCategory(String value) async {
    emit(state.copyWith(category: value));
    await refresh();
  }

  Future<void> setPriceRange(double? min, double? max) async {
    emit(state.copyWith(minPrice: min, maxPrice: max));
    await refresh();
  }

  Future<void> setSortByDistance(bool value) async {
    emit(state.copyWith(sortByDistance: value));
    await refresh();
  }
}
