import 'package:equatable/equatable.dart';

import 'json_helpers.dart';

class ServiceModel extends Equatable {
  const ServiceModel({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.price,
    required this.durationMinutes,
    required this.active,
    required this.providerName,
    required this.providerLat,
    required this.providerLng,
    required this.rating,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    final location = mapOf(json['provider_location']);
    return ServiceModel(
      id: stringOf(json, 'id'),
      name: stringOf(json, 'name', fallback: 'Unnamed service'),
      description: stringOf(json, 'description'),
      category: stringOf(json, 'category', fallback: 'General'),
      price: doubleOf(json, 'price'),
      durationMinutes: intOf(json, 'duration_minutes', fallback: 60),
      active: boolOf(json, 'active', fallback: true),
      providerName:
          stringOf(json, 'provider_name', fallback: 'ServeEasy partner'),
      providerLat: doubleOf(location, 'lat'),
      providerLng: doubleOf(location, 'lng'),
      rating: doubleOf(json, 'rating'),
    );
  }

  final String id;
  final String name;
  final String description;
  final String category;
  final double price;
  final int durationMinutes;
  final bool active;
  final String providerName;
  final double providerLat;
  final double providerLng;
  final double rating;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'category': category,
        'price': price,
        'duration_minutes': durationMinutes,
        'active': active,
        'provider_name': providerName,
        'provider_location': {'lat': providerLat, 'lng': providerLng},
        'rating': rating,
      };

  @override
  List<Object?> get props => [id, name, category, price, active];
}
