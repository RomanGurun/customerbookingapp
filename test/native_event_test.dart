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

  test('parses foreground notifications separately from taps', () {
    final event = NativeEventBridge.parse(<String, dynamic>{
      'native_event': 'notification_received',
      'type': 'status_changed',
      'booking_id': 'b3',
      'aps': <String, dynamic>{
        'alert': <String, dynamic>{
          'title': 'Status changed',
          'body': 'Your booking is now in progress.',
        },
      },
    });

    expect(event, isA<PushReceivedEvent>());
    final push = event as PushReceivedEvent;
    expect(push.bookingId, 'b3');
    expect(push.title, 'Status changed');
  });

  test('parses the APNs device token event', () {
    final event = NativeEventBridge.parse(<String, dynamic>{
      'native_event': 'push_token',
      'token': 'abc123',
    });

    expect(event, isA<PushTokenEvent>());
    expect((event as PushTokenEvent).token, 'abc123');
  });

  test('ignores an empty device token', () {
    final event = NativeEventBridge.parse(<String, dynamic>{
      'native_event': 'push_token',
      'token': '',
    });

    expect(event, isA<UnknownNativeEvent>());
  });

  test('parses flat notification payloads without aps wrapper', () {
    final event = NativeEventBridge.parse(<String, dynamic>{
      'native_event': 'notification_received',
      'type': 'status_changed',
      'booking_id': 'b4',
      'title': 'Booking confirmed',
      'body': 'Your Haircut & styling booking (#b4) is now confirmed.',
    });

    expect(event, isA<PushReceivedEvent>());
    final push = event as PushReceivedEvent;
    expect(push.bookingId, 'b4');
    expect(push.title, 'Booking confirmed');
    expect(push.body, contains('#b4'));
  });
}
