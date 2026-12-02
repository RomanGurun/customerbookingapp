import 'dart:async' show unawaited;
import 'dart:convert';

import '../../../core/errors/failure.dart';
import '../../../core/logger/app_logger.dart';
import '../../../domain/booking_rules.dart';
import '../../local/hive_cache.dart';
import '../../models/auth_session.dart';
import '../../models/booking.dart';
import '../../models/booking_status.dart';
import '../../models/paged.dart';
import '../../models/service_model.dart';
import '../../models/slot.dart';
import '../../models/user.dart';
import '../../realtime/booking_event.dart';
import '../../realtime/realtime_client.dart';
import '../../repository.dart';
import '../../secure_token_store.dart';
import 'mock_data.dart';

/// In-app fake API implementing the contract from the assessment.
class MockRepository implements Repository {
  MockRepository({
    required this.tokenStore,
    required this.realtime,
    this.cache,
    this.latency = const Duration(milliseconds: 250),
  }) {
    _resetData();
  }

  final SecureTokenStore tokenStore;
  final RealtimeClient realtime;
  final HiveCache? cache;
  final Duration latency;

  late List<Map<String, dynamic>> _services;
  late List<Map<String, dynamic>> _slots;
  late List<Map<String, dynamic>> _bookings;
  String _customerName = 'You';
  late int _nextBookingNumber;

  void _resetData() {
    _customerName = 'You';
    _services = _clone(buildMockServices());
    _slots = _clone(buildMockSlots());
    _bookings = _clone(buildMockBookings(customerName: _customerName));
    _nextBookingNumber = _bookings.length + 1;
  }

  void _syncCustomerName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _customerName = trimmed;
    for (final booking in _bookings) {
      booking['customer_name'] = trimmed;
    }
  }

  List<Map<String, dynamic>> _clone(List<Map<String, dynamic>> source) =>
      (jsonDecode(jsonEncode(source)) as List<dynamic>)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

  Future<T> _delay<T>(T value) async {
    await Future<void>.delayed(latency);
    return value;
  }

  Future<T> _fail<T>(Failure failure) async {
    await Future<void>.delayed(latency);
    throw failure;
  }

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (!_emailPattern.hasMatch(email) || password.length < 8) {
      return _fail(const ValidationFailure('Invalid email or short password'));
    }
    if (email.toLowerCase() == 'expired@serveeasy.test') {
      return _fail(const UnauthorizedFailure('Token expired'));
    }

    final session = AuthSession(
      user: User(
        id: 'u1',
        name: email.split('@').first,
        email: email,
        role: 'CUSTOMER',
      ),
      token: 'mock-jwt-$email',
      expiresIn: 3600,
    );
    await tokenStore.saveToken(session.token);
    _syncCustomerName(session.user.name);
    AppLogger.instance.info('Mock login succeeded', tag: 'auth');
    return _delay(session);
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    if (name.trim().isEmpty ||
        !_emailPattern.hasMatch(email) ||
        password.length < 8) {
      return _fail(
          const ValidationFailure('Please check the registration form'));
    }
    if (email.toLowerCase().contains('exists')) {
      return _fail(const ValidationFailure('An account already exists'));
    }
    final session = AuthSession(
      user: User(id: 'u2', name: name.trim(), email: email, role: 'CUSTOMER'),
      token: 'mock-jwt-$email',
      expiresIn: 3600,
    );
    await tokenStore.saveToken(session.token);
    _syncCustomerName(session.user.name);
    return _delay(session);
  }

  @override
  Future<void> logout() async {
    await tokenStore.deleteToken();
    await cache?.clearAll();
    _resetData();
    return _delay(null);
  }

  @override
  Future<Paged<ServiceModel>> getServices({
    int page = 1,
    int size = 20,
    String? q,
    String? category,
    double? minPrice,
    double? maxPrice,
    double? lat,
    double? lng,
    bool sortByDistance = false,
  }) async {
    if (q == 'boom') {
      return _fail(const ServerFailure('Server error. Please retry.'));
    }

    var items = _services.where((item) => item['active'] == true).toList();

    if (q != null && q.trim().isNotEmpty) {
      final needle = q.toLowerCase();
      items = items
          .where(
              (item) => (item['name'] as String).toLowerCase().contains(needle))
          .toList();
    }
    if (category != null && category != 'All') {
      items = items.where((item) => item['category'] == category).toList();
    }
    if (minPrice != null) {
      items =
          items.where((item) => (item['price'] as num) >= minPrice).toList();
    }
    if (maxPrice != null) {
      items =
          items.where((item) => (item['price'] as num) <= maxPrice).toList();
    }

    if (sortByDistance && lat != null && lng != null) {
      items.sort((a, b) {
        final aLocation =
            Map<String, dynamic>.from(a['provider_location'] as Map);
        final bLocation =
            Map<String, dynamic>.from(b['provider_location'] as Map);
        final aDistance = _distance(
            lat, lng, aLocation['lat'] as num, aLocation['lng'] as num);
        final bDistance = _distance(
            lat, lng, bLocation['lat'] as num, bLocation['lng'] as num);
        return aDistance.compareTo(bDistance);
      });
    }

    final total = items.length;
    final start = ((page - 1) * size).clamp(0, total).toInt();
    final end = (start + size).clamp(0, total).toInt();
    final paged = Paged<ServiceModel>(
      items: items
          .sublist(start, end)
          .map((item) => ServiceModel.fromJson(item))
          .toList(),
      page: page,
      total: total,
    );
    if (page == 1 &&
        (q == null || q.trim().isEmpty) &&
        (category == null || category == 'All') &&
        minPrice == null &&
        maxPrice == null) {
      await cache?.cacheServices(paged.items);
    }
    return _delay(paged);
  }

  double _distance(num lat1, num lng1, num lat2, num lng2) {
    final dx = (lat1 - lat2).toDouble();
    final dy = (lng1 - lng2).toDouble();
    return dx * dx + dy * dy;
  }

  @override
  Future<ServiceModel> getService(String id) async {
    if (id == 'missing') {
      return _fail(const NotFoundFailure('Service not found'));
    }
    final item = _services.firstWhere(
      (service) => service['id'] == id,
      orElse: () => throw const NotFoundFailure('Service not found'),
    );
    return _delay(ServiceModel.fromJson(item));
  }

  @override
  Future<List<Slot>> getSlots(String serviceId, DateTime date) async {
    final key = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final slots = _slots
        .where((slot) => slot['service_id'] == serviceId && slot['date'] == key)
        .map((slot) => Slot.fromJson(slot))
        .toList();
    return _delay(slots);
  }

  @override
  Future<Booking> createBooking({
    required String serviceId,
    required DateTime date,
    required String slotId,
    required String notes,
    String? address,
  }) async {
    if (slotId == 'taken') {
      return _fail(const ConflictFailure('This slot was just taken'));
    }

    final slot = _slots.firstWhere(
      (item) => item['id'] == slotId,
      orElse: () => throw const NotFoundFailure('Slot not found'),
    );
    if (slot['available'] != true) {
      return _fail(const ConflictFailure('This slot is no longer available'));
    }

    slot['available'] = false;
    final service = await getService(serviceId);
    final nowIso = DateTime.now().toIso8601String();
    final resolvedAddress = (address != null && address.trim().isNotEmpty)
        ? address.trim()
        : 'Lazimpat, Ward 2, Kathmandu';
    final json = <String, dynamic>{
      'id': 'b${_nextBookingNumber++}',
      'service_id': serviceId,
      'service_name': service.name,
      'customer_name': _customerName,
      'date': date.toIso8601String(),
      'slot': slot,
      'status': 'PENDING',
      'notes': notes,
      'address': resolvedAddress,
      'created_at': nowIso,
      'updated_at': nowIso,
      'timeline': [
        {
          'status': 'PENDING',
          'changed_at': nowIso,
          'note': 'Booking created',
        },
      ],
    };
    _bookings.insert(0, json);
    await cache?.cacheBookings(_bookings.map(Booking.fromJson).toList());
    AppLogger.instance.info('Mock booking created', tag: 'booking');
    return _delay(Booking.fromJson(json));
  }

  @override
  Future<Paged<Booking>> getBookings({String? status, int page = 1}) async {
    var items = _bookings;
    if (status == 'UPCOMING') {
      items = items
          .where((item) =>
              item['status'] == 'PENDING' ||
              item['status'] == 'CONFIRMED' ||
              item['status'] == 'IN_PROGRESS')
          .toList();
    } else if (status != null && status != 'ALL') {
      items = items.where((item) => item['status'] == status).toList();
    }
    final total = items.length;
    final start = ((page - 1) * 20).clamp(0, total).toInt();
    final end = (start + 20).clamp(0, total).toInt();
    final result = Paged<Booking>(
      items: items.sublist(start, end).map(Booking.fromJson).toList(),
      page: page,
      total: total,
    );
    if (page == 1 && (status == null || status == 'ALL')) {
      await cache?.cacheBookings(result.items);
    }
    return _delay(result);
  }

  @override
  Future<Booking> getBooking(String id) async {
    if (id == 'missing') {
      return _fail(const NotFoundFailure('Booking not found'));
    }
    final item = _bookings.firstWhere(
      (booking) => booking['id'] == id,
      orElse: () => throw const NotFoundFailure('Booking not found'),
    );
    return _delay(Booking.fromJson(item));
  }

  @override
  Future<Booking> cancelBooking(String id) async {
    final item = _bookings.firstWhere(
      (booking) => booking['id'] == id,
      orElse: () => throw const NotFoundFailure('Booking not found'),
    );
    final current = BookingStatusX.fromWire(item['status'] as String);
    if (!BookingRules.canCancel(current)) {
      return _fail(
          const ConflictFailure('This booking can no longer be cancelled'));
    }
    item['status'] = 'CANCELLED';
    item['updated_at'] = DateTime.now().toIso8601String();
    (item['timeline'] as List<dynamic>).add({
      'status': 'CANCELLED',
      'changed_at': item['updated_at'],
      'note': 'Cancelled by customer',
    });
    realtime.emit(BookingStatusEvent(
      bookingId: id,
      status: BookingStatus.cancelled,
      updatedAt: DateTime.parse(item['updated_at'] as String),
    ));
    await cache?.cacheBookings(_bookings.map(Booking.fromJson).toList());
    return _delay(Booking.fromJson(item));
  }

  @override
  Future<void> registerDevice(String token) async {
    AppLogger.instance.info('Mock device token registered', tag: 'push');
    return _delay(null);
  }

  @override
  Stream<BookingStatusEvent> get statusEvents => realtime.events;

  @override
  bool get supportsMockStatus => true;

  @override
  void emitMockStatus({
    required String bookingId,
    required BookingStatus status,
  }) {
    final item = _bookings.firstWhere(
      (booking) => booking['id'] == bookingId,
      orElse: () => throw const NotFoundFailure('Booking not found'),
    );
    final current = BookingStatusX.fromWire(item['status'] as String);
    BookingRules.assertTransition(current, status);

    item['status'] = status.wireValue;
    item['updated_at'] = DateTime.now().toIso8601String();
    (item['timeline'] as List<dynamic>).add({
      'status': status.wireValue,
      'changed_at': item['updated_at'],
      'note': 'Updated via live WebSocket (demo)',
    });
    if (cache != null) {
      unawaited(cache!.cacheBookings(_bookings.map(Booking.fromJson).toList()));
    }
    realtime.emit(BookingStatusEvent(
      bookingId: bookingId,
      status: status,
      updatedAt: DateTime.parse(item['updated_at'] as String),
    ));
  }
}
