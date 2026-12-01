import 'package:equatable/equatable.dart';

class Paged<T> extends Equatable {
  const Paged({
    required this.items,
    required this.page,
    required this.total,
  });

  factory Paged.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) parser,
  ) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return Paged<T>(
      items: rawItems
          .map((item) => parser(Map<String, dynamic>.from(item as Map)))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      total: (json['total'] as num?)?.toInt() ?? rawItems.length,
    );
  }

  final List<T> items;
  final int page;
  final int total;

  bool get hasMore => page * 20 < total;

  Paged<T> copyWithItems(List<T> newItems) => Paged<T>(
        items: newItems,
        page: page,
        total: total,
      );

  @override
  List<Object?> get props => [items, page, total];
}
