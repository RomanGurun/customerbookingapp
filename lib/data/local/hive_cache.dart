import 'package:hive_flutter/hive_flutter.dart';

import '../models/booking.dart';
import '../models/service_model.dart';

/// Local mirror of services and bookings.
///
/// The UI reads from this cache first; REST and WebSocket are sync sources.
class HiveCache {
  HiveCache._();

  static const _servicesBox = 'serveeasy_services';
  static const _bookingsBox = 'serveeasy_bookings';

  static Future<HiveCache> init() async {
    await Hive.initFlutter();
    await Hive.openBox<dynamic>(_servicesBox);
    await Hive.openBox<dynamic>(_bookingsBox);
    return HiveCache._();
  }

  Future<void> cacheServices(List<ServiceModel> items) =>
      _write(_servicesBox, items.map((item) => item.toJson()).toList());

  List<ServiceModel> readServices() => _read(_servicesBox)
      .map(ServiceModel.fromJson)
      .toList(growable: false);

  Future<void> cacheBookings(List<Booking> items) =>
      _write(_bookingsBox, items.map((item) => item.toJson()).toList());

  List<Booking> readBookings() =>
      _read(_bookingsBox).map(Booking.fromJson).toList(growable: false);

  Future<void> clearAll() async {
    await Hive.box<dynamic>(_servicesBox).clear();
    await Hive.box<dynamic>(_bookingsBox).clear();
  }

  Future<void> _write(String name, List<Map<String, dynamic>> items) async {
    final box = Hive.box<dynamic>(name);
    await box.put('items', items);
    await box.put('saved_at', DateTime.now().toIso8601String());
  }

  List<Map<String, dynamic>> _read(String name) {
    final box = Hive.box<dynamic>(name);
    final raw = box.get('items', defaultValue: <dynamic>[]) as List<dynamic>;
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }
}
