import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/data/native/native_events.dart';

void main() {
  test('parses APNs payload into a typed push event', () {
    final event = NativeEventBridge.parse(<String, dynamic>{
      'native_event': 'notification_opened',
      'type': 'booking_confirmed',
      'booking_id': '101',
      'aps': <String, dynamic>{
        'alert': <String, dynamic>{
          'title': 'Booking confirmed',
          'body': 'Your booking #101 is confirmed.',
        },
      },
    });

    expect(event, isA<PushOpenedEvent>());
    final push = event as PushOpenedEvent;
    expect(push.type, 'booking_confirmed');
    expect(push.bookingId, '101');
    expect(push.title, 'Booking confirmed');
    expect(push.body, contains('#101'));
  });

  test('parses deep links into a typed event', () {
    final event = NativeEventBridge.parse(<String, dynamic>{
      'native_event': 'deep_link_opened',
      'url': 'serveeasy://bookings/101',
      'booking_id': '101',
    });

    expect(event, isA<DeepLinkOpenedEvent>());
    expect((event as DeepLinkOpenedEvent).bookingId, '101');
  });
}
