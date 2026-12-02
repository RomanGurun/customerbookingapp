import 'package:equatable/equatable.dart';

import '../../data/models/service_model.dart';

enum ServicesStatus { initial, loading, success, failure }

class ServicesState extends Equatable {
  const ServicesState({
    this.status = ServicesStatus.initial,
    this.items = const [],
    this.page = 1,
    this.hasMore = false,
    this.query = '',
    this.category = 'All',
    this.minPrice,
    this.maxPrice,
    this.sortByDistance = false,
    this.offline = false,
    this.message = '',
  });

  final ServicesStatus status;
  final List<ServiceModel> items;
  final int page;
  final bool hasMore;
  final String query;
  final String category;
  final double? minPrice;
  final double? maxPrice;
  final bool sortByDistance;
  final bool offline;
  final String message;

  bool get isEmpty => status == ServicesStatus.success && items.isEmpty;

  ServicesState copyWith({
    ServicesStatus? status,
    List<ServiceModel>? items,
    int? page,
    bool? hasMore,
    String? query,
    String? category,
    double? minPrice,
    double? maxPrice,
    bool? sortByDistance,
    bool? offline,
    String? message,
    bool clearPrice = false,
    bool clearMinPrice = false,
    bool clearMaxPrice = false,
  }) {
    return ServicesState(
      status: status ?? this.status,
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      query: query ?? this.query,
      category: category ?? this.category,
      minPrice: clearPrice || clearMinPrice ? null : minPrice ?? this.minPrice,
      maxPrice: clearPrice || clearMaxPrice ? null : maxPrice ?? this.maxPrice,
      sortByDistance: sortByDistance ?? this.sortByDistance,
      offline: offline ?? this.offline,
      message: message ?? this.message,
    );
  }

  @override
  List<Object?> get props => [
        status,
        items,
        page,
        hasMore,
        query,
        category,
        minPrice,
        maxPrice,
        sortByDistance,
        offline,
        message,
      ];
}
