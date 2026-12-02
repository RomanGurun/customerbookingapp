import '../../core/errors/failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../local/hive_cache.dart';
import '../models/auth_session.dart';
import '../models/booking.dart';
import '../models/booking_status.dart';
import '../models/json_helpers.dart';
import '../models/paged.dart';
import '../models/service_model.dart';
import '../models/slot.dart';
import '../realtime/booking_event.dart';
import '../realtime/realtime_client.dart';
import '../repository.dart';
import '../secure_token_store.dart';

/// REST-backed repository. Hive is the offline read path.
class ApiRepository implements Repository {
  ApiRepository({
    required this.api,
    required this.tokenStore,
    required this.realtime,
    this.cache,
  });

  final ApiClient api;
  final SecureTokenStore tokenStore;
  final RealtimeClient realtime;
  final HiveCache? cache;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final json = await api.post(
      ApiEndpoints.login,
      data: {'email': email, 'password': password},
    );
    final session = AuthSession.fromJson(mapOf(json));
    await tokenStore.saveToken(session.token);
    return session;
  }

  @override
  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final json = await api.post(
      ApiEndpoints.register,
      data: {'name': name, 'email': email, 'password': password},
    );
    final session = AuthSession.fromJson(mapOf(json));
    await tokenStore.saveToken(session.token);
    return session;
  }

  @override
  Future<void> logout() async {
    await tokenStore.deleteToken();
    await cache?.clearAll();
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
    final query = <String, dynamic>{
      'page': page,
      'size': size,
      if (q != null && q.isNotEmpty) 'q': q,
      if (category != null && category != 'All') 'category': category,
      if (minPrice != null) 'min_price': minPrice,
      if (maxPrice != null) 'max_price': maxPrice,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (sortByDistance) 'sort': 'distance',
    };
    try {
      final json = await api.get(ApiEndpoints.services, queryParameters: query);
      final result = Paged<ServiceModel>.fromJson(
        mapOf(json),
        ServiceModel.fromJson,
      );
      await cache?.cacheServices(result.items);
      return result;
    } on NetworkFailure {
      final cached = cache?.readServices() ?? const <ServiceModel>[];
      if (cached.isEmpty) rethrow;
      var items = cached.where((item) => item.active).toList();
      if (q != null && q.isNotEmpty) {
        items = items
            .where((item) => item.name.toLowerCase().contains(q.toLowerCase()))
            .toList();
      }
      if (category != null && category != 'All') {
        items = items.where((item) => item.category == category).toList();
      }
      return Paged<ServiceModel>(items: items, page: page, total: items.length);
    }
  }

  @override
  Future<ServiceModel> getService(String id) async {
    try {
      final json = await api.get(ApiEndpoints.service(id));
      return ServiceModel.fromJson(mapOf(json));
    } on NetworkFailure {
      for (final service in cache?.readServices() ?? const <ServiceModel>[]) {
        if (service.id == id) return service;
      }
      rethrow;
    }
  }

  @override
  Future<List<Slot>> getSlots(String serviceId, DateTime date) async {
    final json = await api.get(
      ApiEndpoints.slots(serviceId),
      queryParameters: {'date': date.toIso8601String()},
    );
    final raw = json is List ? json : const <dynamic>[];
    return raw.map((item) => Slot.fromJson(mapOf(item))).toList();
  }

  @override
  Future<Booking> createBooking({
    required String serviceId,
    required DateTime date,
    required String slotId,
    required String notes,
  }) async {
    final json = await api.post(
      ApiEndpoints.bookings,
      data: {
        'service_id': serviceId,
        'date': date.toIso8601String(),
        'slot_id': slotId,
        'notes': notes,
      },
    );
    return Booking.fromJson(mapOf(json));
  }

  @override
  Future<Paged<Booking>> getBookings({String? status, int page = 1}) async {
    final query = <String, dynamic>{
      'status': status ?? 'ALL',
      'page': page,
    };
    try {
      final json =
          await api.get(ApiEndpoints.myBookings, queryParameters: query);
      final result = Paged<Booking>.fromJson(mapOf(json), Booking.fromJson);
      // Keep a complete snapshot for offline use; filtered responses would
      // otherwise replace the cache with a subset.
      if (status == null || status == 'ALL') {
        await cache?.cacheBookings(result.items);
      }
      return result;
    } on NetworkFailure {
      var cached = cache?.readBookings() ?? const <Booking>[];
      if (status != null && status != 'ALL') {
        cached =
            cached.where((item) => item.status.wireValue == status).toList();
      }
      if (cached.isEmpty) rethrow;
      return Paged<Booking>(items: cached, page: page, total: cached.length);
    }
  }

  @override
  Future<Booking> getBooking(String id) async {
    try {
      final json = await api.get(ApiEndpoints.booking(id));
      return Booking.fromJson(mapOf(json));
    } on NetworkFailure {
      for (final booking in cache?.readBookings() ?? const <Booking>[]) {
        if (booking.id == id) return booking;
      }
      rethrow;
    }
  }

  @override
  Future<Booking> cancelBooking(String id) async {
    final json = await api.post(ApiEndpoints.cancelBooking(id));
    return Booking.fromJson(mapOf(json));
  }

  @override
  Future<void> registerDevice(String token) async {
    await api.post(ApiEndpoints.devices, data: {'token': token});
  }

  @override
  Stream<BookingStatusEvent> get statusEvents => realtime.events;

  @override
  bool get supportsMockStatus => false;

  @override
  void emitMockStatus({
    required String bookingId,
    required BookingStatus status,
  }) {
    // No-op in the real flavour; admin changes arrive over the WebSocket.
  }
}
