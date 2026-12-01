import 'package:hive_flutter/hive_flutter.dart';

import '../models/booking.dart';
import '../models/service_model.dart';
import '../models/user.dart';

/// Local mirror of services, bookings and the last signed-in user.
/// The JWT itself is never written here; it lives in the Keychain.
class HiveCache {
  HiveCache._();

  static const _servicesBox = 'serveeasy_services';
  static const _bookingsBox = 'serveeasy_bookings';
  static const _userBox = 'serveeasy_user';

  static Future<HiveCache> init() async {
    await Hive.initFlutter();
    await Hive.openBox<dynamic>(_servicesBox);
    await Hive.openBox<dynamic>(_bookingsBox);
    await Hive.openBox<dynamic>(_userBox);
    return HiveCache._();
  }

  Future<void> cacheServices(List<ServiceModel> items) =>
      _write(_servicesBox, items.map((item) => item.toJson()).toList());

  List<ServiceModel> readServices() =>
      _read(_servicesBox).map(ServiceModel.fromJson).toList(growable: false);

  Future<void> cacheBookings(List<Booking> items) =>
      _write(_bookingsBox, items.map((item) => item.toJson()).toList());

  List<Booking> readBookings() =>
      _read(_bookingsBox).map(Booking.fromJson).toList(growable: false);

  Future<void> cacheUser(User user) async {
    await Hive.box<dynamic>(_userBox).put('user', user.toJson());
  }

  User? readUser() {
    final raw = Hive.box<dynamic>(_userBox).get('user');
    if (raw == null) return null;
    return User.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  Future<void> clearAll() async {
    await Hive.box<dynamic>(_servicesBox).clear();
    await Hive.box<dynamic>(_bookingsBox).clear();
    await Hive.box<dynamic>(_userBox).clear();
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
