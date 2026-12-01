import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/data/models/auth_session.dart';
import 'package:customer_booking/data/models/booking.dart';
import 'package:customer_booking/data/models/booking_status.dart';
import 'package:customer_booking/data/models/paged.dart';
import 'package:customer_booking/data/models/service_model.dart';

void main() {
  test('parses auth session with token and role', () {
    final session = AuthSession.fromJson({
      'user': {
        'id': 'u1',
        'name': 'Aisha',
        'email': 'aisha@test.com',
        'role': 'customer',
      },
      'access_token': 'jwt-123',
      'expires_in': 3600,
    });

    expect(session.token, 'jwt-123');
    expect(session.user.name, 'Aisha');
    expect(session.user.role, 'CUSTOMER');
    expect(session.user.isStaff, isFalse);
    expect(session.expiresIn, 3600);
  });

  test('parses service including provider location', () {
    final service = ServiceModel.fromJson({
      'id': 's1',
      'name': 'Deep cleaning',
      'description': 'Home cleaning',
      'category': 'Cleaning',
      'price': 180.5,
      'duration_minutes': '120',
      'active': true,
      'provider_name': 'Clean Co',
      'provider_location': {'lat': 51.5, 'lng': -0.12},
      'rating': 4.8,
    });

    expect(service.price, 180.5);
    expect(service.durationMinutes, 120);
    expect(service.providerLat, closeTo(51.5, 0.0001));
    expect(service.providerLng, closeTo(-0.12, 0.0001));
  });

  test('parses booking status timeline', () {
    final booking = Booking.fromJson({
      'id': 'b1',
      'service_id': 's1',
      'service_name': 'Deep cleaning',
      'customer_name': 'Aisha',
      'date': '2026-12-05T10:00:00.000',
      'slot': {
        'id': 'slot-1',
        'start_time': '2026-12-05T10:00:00.000',
        'available': true,
      },
      'status': 'CONFIRMED',
      'notes': 'Ring the bell',
      'address': '12 Baker Street',
      'created_at': '2026-12-01T08:00:00.000',
      'updated_at': '2026-12-01T09:00:00.000',
      'timeline': [
        {
          'status': 'PENDING',
          'changed_at': '2026-12-01T08:00:00.000',
        },
        {
          'status': 'CONFIRMED',
          'changed_at': '2026-12-01T09:00:00.000',
        },
      ],
    });

    expect(booking.status, BookingStatus.confirmed);
    expect(booking.timeline.length, 2);
    expect(booking.timeline.last.status, BookingStatus.confirmed);
    expect(booking.slot.available, isTrue);
  });

  test('parses paged response', () {
    final paged = Paged<ServiceModel>.fromJson(
      {
        'items': [
          {
            'id': 's1',
            'name': 'One',
            'provider_location': {'lat': 0.0, 'lng': 0.0},
          },
        ],
        'page': 2,
        'total': 11,
      },
      ServiceModel.fromJson,
    );

    expect(paged.items.single.name, 'One');
    expect(paged.page, 2);
    expect(paged.total, 11);
  });
}
