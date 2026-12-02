import 'realtime/booking_event.dart';
import 'models/auth_session.dart';
import 'models/booking.dart';
import 'models/booking_status.dart';
import 'models/paged.dart';
import 'models/service_model.dart';
import 'models/slot.dart';

abstract class Repository {
  Future<AuthSession> login({required String email, required String password});

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> logout();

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
  });

  Future<ServiceModel> getService(String id);

  Future<List<Slot>> getSlots(String serviceId, DateTime date);

  Future<Booking> createBooking({
    required String serviceId,
    required DateTime date,
    required String slotId,
    required String notes,
    String? address,
  });

  Future<Paged<Booking>> getBookings({String? status, int page = 1});

  Future<Booking> getBooking(String id);

  Future<Booking> cancelBooking(String id);

  Future<void> registerDevice(String token);

  Stream<BookingStatusEvent> get statusEvents;

  /// True for the in-app mock so the UI can offer a live-update control.
  bool get supportsMockStatus => false;

  /// Dev-only helper so reviewers can trigger a live status change.
  void emitMockStatus(
      {required String bookingId, required BookingStatus status});
}
